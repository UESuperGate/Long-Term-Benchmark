<?php
// Route the isolated /blog site without a production web server or rewrite rules.
$root = realpath(__DIR__ . '/../_sources/integration-services/wordpress-7.2');
$path = rawurldecode(parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH));
if ($path !== '/blog' && !str_starts_with($path, '/blog/')) {
    http_response_code(404);
    exit;
}
$relative = substr($path, strlen('/blog'));
$file = realpath($root . ($relative === '' || $relative === '/' ? '/index.php' : $relative));
if (!$file || !str_starts_with($file, $root . DIRECTORY_SEPARATOR) || !is_file($file)) {
    http_response_code(404);
    exit;
}
if (pathinfo($file, PATHINFO_EXTENSION) !== 'php') {
    $types = ['css' => 'text/css', 'js' => 'application/javascript', 'png' => 'image/png',
              'jpg' => 'image/jpeg', 'svg' => 'image/svg+xml', 'pdf' => 'application/pdf'];
    header('Content-Type: ' . ($types[pathinfo($file, PATHINFO_EXTENSION)] ?? 'application/octet-stream'));
    readfile($file);
    exit;
}
$_SERVER['SCRIPT_FILENAME'] = $file;
$_SERVER['SCRIPT_NAME'] = '/blog/' . substr(str_replace('\\', '/', $file), strlen(str_replace('\\', '/', $root)) + 1);
$_SERVER['PHP_SELF'] = $_SERVER['SCRIPT_NAME'];
chdir(dirname($file));
require $file;
