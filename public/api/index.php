<?php
/**
 * RESTful API front controller built with the Flight PHP framework.
 *
 * Every endpoint lives under /api/250718221-250220258/v1, so both group
 * members' full student IDs appear in every API URL. This file holds no
 * business logic: it maps HTTP method + path to the named handler functions
 * in src/Api/, exactly as before, but routing is now performed by Flight.
 */
declare(strict_types=1);

use App\Http\Response;

require dirname(__DIR__, 2) . '/src/bootstrap.php';
require dirname(__DIR__, 2) . '/src/Api/helpers.php';
require dirname(__DIR__, 2) . '/src/Api/Create.php';
require dirname(__DIR__, 2) . '/src/Api/Read.php';
require dirname(__DIR__, 2) . '/src/Api/Update.php';
require dirname(__DIR__, 2) . '/src/Api/Delete.php';

$autoload = dirname(__DIR__, 2) . '/vendor/autoload.php';
if (!is_file($autoload)) {
    Response::error(
        500,
        'dependencies_missing',
        'Composer dependencies are not installed. Run "composer install" in the project root.'
    );
}
require $autoload;

$request = api_request();
$base = api_base_path();

// CORS is only opened in debug mode, where the front end may run on another port.
// Authorization is listed explicitly because bearer tokens are sent in a header.
$origin = $_SERVER['HTTP_ORIGIN'] ?? '';
if ($origin !== '' && (bool) config('debug')) {
    header('Access-Control-Allow-Origin: ' . $origin);
    header('Access-Control-Allow-Credentials: true');
    header('Access-Control-Allow-Methods: GET, POST, PATCH, PUT, DELETE, OPTIONS');
    header('Access-Control-Allow-Headers: Content-Type, X-Requested-With, Authorization');
    header('Access-Control-Expose-Headers: Location');
}

// Preflight requests are answered before routing.
if ($request->method() === 'OPTIONS') {
    http_response_code(204);
    exit;
}

// Let the existing JSON exception handler in bootstrap.php format every error.
Flight::set('flight.handle_errors', false);
Flight::set('flight.log_errors', false);

// JSON 404 and 405 responses instead of Flight's default HTML pages.
Flight::map('notFound', static function (): void {
    Response::error(404, 'not_found', 'Endpoint not found');
});
Flight::map('methodNotFound', static function ($route): void {
    $allowed = isset($route->methods) && is_array($route->methods) ? implode(', ', $route->methods) : '';
    if ($allowed !== '' && !headers_sent()) {
        header('Allow: ' . $allowed);
    }
    Response::error(405, 'method_not_allowed', 'Method not allowed for this endpoint');
});

// Flight's Request removes the front-controller directory (for example /api)
// from REQUEST_URI before matching. Register routes relative to that directory
// so the browser still sees /api/250718221-250220258/v1/... while Flight matches
// /250718221-250220258/v1/...
$routeBase = $base;
$scriptDir = str_replace('\\', '/', dirname($_SERVER['SCRIPT_NAME'] ?? ''));
if ($scriptDir !== '/' && $scriptDir !== '.' && strpos($routeBase, $scriptDir) === 0) {
    $routeBase = substr($routeBase, strlen($scriptDir));
}

/** Register one Flight route under the student-ID API prefix. */
$route = static function (string $method, string $path, string $handler) use ($routeBase): void {
    Flight::route($method . ' ' . $routeBase . $path, $handler);
};

// ---------- Health ----------
$route('GET', '/health', 'healthCheck');

// ---------- Auth and account ----------
$route('POST', '/auth/register', 'registerUser');
$route('POST', '/auth/login', 'login');
$route('POST', '/auth/forgot-password', 'requestPasswordReset');
$route('POST', '/auth/reset-password', 'resetPassword');
$route('POST', '/auth/logout', 'logout');
$route('GET', '/auth/me', 'me');
$route('PATCH', '/account', 'updateAccount');
$route('POST', '/account/password', 'changePassword');
$route('POST', '/account/avatar', 'updateAvatar');

// ---------- Site stats ----------
$route('GET', '/stats', 'getStats');

// ---------- Products ----------
// Register concrete paths before /products/@id so they are not captured as an id.
$route('GET', '/categories', 'listCategories');
$route('GET', '/products/mine', 'listMyProducts');
$route('GET', '/products', 'listProducts');
$route('POST', '/products', 'createProduct');
$route('POST', '/products/@id/report', 'reportProduct');
$route('GET', '/products/@id/reviews', 'listProductReviews');
$route('GET', '/products/@id/comments', 'listProductComments');
$route('POST', '/products/@id/comments', 'createProductComment');
$route('DELETE', '/products/@id/comments/@commentId', 'deleteProductComment');
$route('GET', '/products/@id/image', 'readProductImage');
$route('GET', '/products/@id/ebay-price', 'getEbayPrice');
$route('GET', '/products/@id', 'readProduct');
$route('PATCH', '/products/@id', 'updateProduct');
$route('PUT', '/products/@id', 'updateProduct');
$route('POST', '/products/@id', 'updateProduct');
$route('DELETE', '/products/@id', 'deleteProduct');

// ---------- Users ----------
$route('GET', '/users/@id/reviews', 'listSellerReviews');
$route('GET', '/users/@id/comments', 'listProfileComments');
$route('POST', '/users/@id/comments', 'createProfileComment');
$route('DELETE', '/users/@id/comments/@commentId', 'deleteProfileComment');
$route('POST', '/users/withdraw', 'withdrawFunds');
$route('GET', '/users/@id', 'readUser');

// ---------- Admin ----------
$route('GET', '/admin/users', 'adminListUsers');
$route('PATCH', '/admin/users/@id', 'adminUpdateUser');
$route('GET', '/admin/products', 'adminListProducts');
$route('PATCH', '/admin/products/@id', 'adminUpdateProduct');
$route('DELETE', '/admin/products/@id', 'adminDeleteProduct');
$route('GET', '/admin/orders', 'adminListOrders');
$route('POST', '/admin/orders/@id/release', 'adminReleaseOrder');
$route('POST', '/admin/orders/@id/refund', 'adminRefundOrder');
$route('GET', '/admin/reports', 'adminListReports');
$route('PATCH', '/admin/reports/@id', 'adminUpdateReport');
$route('GET', '/admin/reviews', 'adminListReviews');
$route('PATCH', '/admin/reviews/@id', 'adminUpdateReview');
$route('GET', '/admin/product-comments', 'adminListProductComments');
$route('PATCH', '/admin/product-comments/@id', 'adminUpdateProductComment');
$route('GET', '/admin/profile-comments', 'adminListProfileComments');
$route('PATCH', '/admin/profile-comments/@id', 'adminUpdateProfileComment');

// ---------- Cart ----------
$route('GET', '/cart', 'listCart');
$route('POST', '/cart', 'addCartItem');
$route('DELETE', '/cart', 'clearCart');
$route('DELETE', '/cart/@id', 'removeCartItem');

// ---------- Orders ----------
$route('GET', '/orders', 'listOrders');
$route('POST', '/orders', 'createOrder');
$route('GET', '/orders/@id', 'readOrder');
$route('PATCH', '/orders/@id', 'updateOrderStatus');
$route('POST', '/orders/@id/pay', 'payOrder');
$route('POST', '/orders/@id/confirm', 'confirmOrder');
$route('POST', '/orders/@id/review', 'createReview');
$route('POST', '/reviews/@id/reply', 'replyToReview');

Flight::start();
