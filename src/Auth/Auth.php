<?php
declare(strict_types=1);

namespace App\Auth;

use App\Database;
use App\Http\ApiException;
use App\Models\User;

/**
 * Bearer-token authentication and role-based authorisation.
 *
 * A client logs in and receives an opaque random token. Only the SHA-256 hash
 * of that token is stored in auth_tokens, so a database leak does not reveal
 * usable credentials. Every protected request must send
 * "Authorization: Bearer <token>"; missing, invalid, revoked and expired tokens
 * are rejected with HTTP 401 and a machine-readable error code.
 */
final class Auth
{
    private const DEFAULT_TOKEN_TTL = 86400;

    private static ?array $cachedUser = null;
    private static bool $resolved = false;
    private static ?int $currentTokenId = null;
    private static ?string $errorCode = null;

    /** Token lifetime in seconds; override with config auth.token_ttl. */
    public static function tokenTtl(): int
    {
        $ttl = (int) config('auth.token_ttl', self::DEFAULT_TOKEN_TTL);
        return $ttl > 0 ? $ttl : self::DEFAULT_TOKEN_TTL;
    }

    private static function authorizationHeader(): string
    {
        foreach (['HTTP_AUTHORIZATION', 'REDIRECT_HTTP_AUTHORIZATION'] as $key) {
            if (!empty($_SERVER[$key]) && is_string($_SERVER[$key])) {
                return trim($_SERVER[$key]);
            }
        }
        if (function_exists('getallheaders')) {
            foreach (getallheaders() as $name => $value) {
                if (strcasecmp((string) $name, 'Authorization') === 0) {
                    return trim((string) $value);
                }
            }
        }
        if (function_exists('apache_request_headers')) {
            foreach (apache_request_headers() as $name => $value) {
                if (strcasecmp((string) $name, 'Authorization') === 0) {
                    return trim((string) $value);
                }
            }
        }
        return '';
    }

    /** Resolve the bearer token once per request and cache the result. */
    private static function resolve(): void
    {
        if (self::$resolved) {
            return;
        }
        self::$resolved = true;
        self::$errorCode = null;

        $header = self::authorizationHeader();
        if ($header === '') {
            self::$errorCode = 'missing_token';
            return;
        }
        if (preg_match('/^Bearer\s+(\S+)$/i', $header, $matches) !== 1) {
            self::$errorCode = 'invalid_token';
            return;
        }

        $tokenHash = hash('sha256', $matches[1]);
        $stmt = Database::conn()->prepare(
            'SELECT id, user_id, expires_at FROM auth_tokens
              WHERE token_hash = ? AND revoked_at IS NULL LIMIT 1'
        );
        $stmt->execute([$tokenHash]);
        $row = $stmt->fetch(\PDO::FETCH_ASSOC);

        if (!is_array($row)) {
            self::$errorCode = 'invalid_token';
            return;
        }
        if (strtotime((string) $row['expires_at']) <= time()) {
            self::$errorCode = 'token_expired';
            return;
        }

        $user = User::find((int) $row['user_id']);
        if ($user === null || (int) ($user['is_active'] ?? 1) === 0) {
            self::$errorCode = 'invalid_token';
            return;
        }

        self::$cachedUser = $user;
        self::$currentTokenId = (int) $row['id'];
        Database::conn()
            ->prepare('UPDATE auth_tokens SET last_used_at = NOW() WHERE id = ?')
            ->execute([self::$currentTokenId]);
    }

    public static function check(): bool
    {
        return self::user() !== null;
    }

    public static function id(): ?int
    {
        $user = self::user();
        return $user === null ? null : (int) $user['id'];
    }

    /** The authenticated user including the password column, or null. Internal use only. */
    public static function user(): ?array
    {
        if (!self::$resolved) {
            self::resolve();
        }
        return self::$cachedUser;
    }

    /** The public shape of the authenticated user, without the password column. */
    public static function publicUser(): ?array
    {
        $user = self::user();
        return $user === null ? null : User::publicView($user, true);
    }

    /**
     * Issue a new bearer token for the user and store only its hash.
     * Returns the plaintext token exactly once.
     */
    public static function login(array $user): string
    {
        $plainToken = bin2hex(random_bytes(32));
        $tokenHash = hash('sha256', $plainToken);
        $expiresAt = date('Y-m-d H:i:s', time() + self::tokenTtl());

        Database::conn()
            ->prepare(
                'INSERT INTO auth_tokens (user_id, token_hash, expires_at, created_at)
                 VALUES (?, ?, ?, NOW())'
            )
            ->execute([(int) $user['id'], $tokenHash, $expiresAt]);

        Database::conn()
            ->prepare('UPDATE users SET last_active_at = NOW() WHERE id = ?')
            ->execute([(int) $user['id']]);

        self::$cachedUser = $user;
        self::$resolved = true;
        self::$errorCode = null;
        self::$currentTokenId = (int) Database::conn()->lastInsertId();

        return $plainToken;
    }

    /** The JSON body returned by login and registration. */
    public static function tokenPayload(array $user, string $token): array
    {
        return [
            'user'       => User::publicView($user, true),
            'token'      => $token,
            'token_type' => 'Bearer',
            'expires_in' => self::tokenTtl(),
        ];
    }

    /** Revoke the token used by this request. Safe to call when there is no valid token. */
    public static function logout(): void
    {
        if (!self::$resolved) {
            self::resolve();
        }
        if (self::$currentTokenId !== null) {
            Database::conn()
                ->prepare('UPDATE auth_tokens SET revoked_at = NOW() WHERE id = ? AND revoked_at IS NULL')
                ->execute([self::$currentTokenId]);
        }
        self::$cachedUser = null;
        self::$resolved = true;
        self::$errorCode = 'missing_token';
        self::$currentTokenId = null;
    }

    /** Drop the per-request cache and reload the user on next access. */
    public static function refresh(): void
    {
        self::$cachedUser = null;
        self::$resolved = false;
        self::$currentTokenId = null;
        self::$errorCode = null;
    }

    // ---------- Guards ----------

    public static function requireAuth(): void
    {
        if (self::user() !== null) {
            return;
        }
        self::resolve();
        $code = self::$errorCode ?? 'invalid_token';
        $message = match ($code) {
            'missing_token' => 'Authentication required: send an Authorization: Bearer <token> header',
            'token_expired' => 'Bearer token has expired. Please log in again.',
            default         => 'Invalid or revoked bearer token',
        };
        throw new ApiException(401, $code, $message);
    }

    public static function requireGuest(): void
    {
        if (self::check()) {
            throw ApiException::conflict('You are already logged in. Please log out first.');
        }
    }

    public static function isAdmin(): bool
    {
        $user = self::user();
        return $user !== null && !empty($user['is_admin']);
    }

    public static function requireAdmin(): void
    {
        self::requireAuth();
        if (!self::isAdmin()) {
            throw ApiException::forbidden('Admin access required');
        }
    }

    /** Ownership check: $ownerId must be the authenticated user. */
    public static function requireOwner(int $ownerId, string $message = 'You can only access your own resources'): void
    {
        self::requireAuth();
        if (self::id() !== $ownerId) {
            throw ApiException::forbidden($message);
        }
    }
}
