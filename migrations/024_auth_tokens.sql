-- 024_auth_tokens.sql
-- Bearer-token authentication (replaces PHP session cookies).
-- Only the SHA-256 hash of each opaque token is stored, never the token itself.

CREATE TABLE IF NOT EXISTS auth_tokens (
    id           INT NOT NULL AUTO_INCREMENT,
    user_id      INT NOT NULL,
    token_hash   CHAR(64) NOT NULL,
    expires_at   DATETIME NOT NULL,
    created_at   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    last_used_at DATETIME NULL,
    revoked_at   DATETIME NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_auth_tokens_hash (token_hash),
    KEY idx_auth_tokens_user (user_id),
    CONSTRAINT fk_auth_tokens_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
