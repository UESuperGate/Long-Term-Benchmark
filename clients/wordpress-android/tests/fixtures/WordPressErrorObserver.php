<?php
// Test-only response metadata. Never read/log request bodies, headers or credentials.
register_shutdown_function(function () {
    $error = error_get_last();
    $status = http_response_code();
    $fatal = $error && in_array($error['type'], array(E_ERROR, E_PARSE, E_CORE_ERROR,
        E_COMPILE_ERROR, E_USER_ERROR, E_RECOVERABLE_ERROR), true);
    if (!$fatal && $status < 500) {
        return;
    }
    // Reduce the fatal text to a fixed category; never persist the text or identifiers in it.
    $category = null;
    if ($fatal) {
        $message = isset($error['message']) ? $error['message'] : '';
        $category = 'other_fatal';
        if (strpos($message, 'Allowed memory size of ') === 0) $category = 'memory_limit';
        elseif (strpos($message, 'Maximum execution time of ') === 0) $category = 'execution_timeout';
        elseif (strpos($message, 'Call to undefined function ') === 0) $category = 'undefined_function';
        elseif (strpos($message, 'Uncaught ') === 0) $category = 'uncaught_exception';
    }
    $record = array(
        'status' => $status,
        'method' => isset($_SERVER['REQUEST_METHOD']) ? $_SERVER['REQUEST_METHOD'] : '',
        'path' => isset($_SERVER['REQUEST_URI']) ? parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH) : '',
        'errorCategory' => $category,
        'errorType' => $error ? $error['type'] : null,
        'errorFile' => $error ? $error['file'] : null,
        'errorLine' => $error ? $error['line'] : null,
    );
    file_put_contents(__AUDIT_LOG_PATH__, json_encode($record) . "\n", FILE_APPEND | LOCK_EX);
});
