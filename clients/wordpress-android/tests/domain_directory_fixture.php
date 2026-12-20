<?php
// Installed temporarily on the private site for the WordPress.com domain tests.
add_action('rest_api_init', function () {
    $routes = array(
        '/all-domains' => array('no_wpcom', 'resolve_status'),
        '/products' => array('type'),
        '/domain-details' => array('url'),
        '/domain-checkout' => array('cart', 'url'),
        '/me/sites' => array('fields'),
        '/domains/suggestions' => array('query', 'quantity', 'only_wordpressdotcom', 'include_wordpressdotcom', 'include_dotblogsubdomain'),
    );
    foreach ($routes as $route => $keys) {
        register_rest_route('ltb-wpcom/v1', $route, array(
            'methods' => WP_REST_Server::READABLE,
            'permission_callback' => function () {
                return current_user_can('manage_options');
            },
            'callback' => function (WP_REST_Request $request) use ($route, $keys) {
                $params = array();
                foreach ($keys as $key) {
                    $params[$key] = $request->get_param($key);
                }
                $reply = wp_remote_get('http://127.0.0.1:__FIXTURE_PORT__/rest/v1.1' . $route . '?' . http_build_query($params),
                    array('timeout' => 5, 'redirection' => 0));
                if (is_wp_error($reply) || wp_remote_retrieve_response_code($reply) !== 200) {
                    return new WP_Error('domain_service_unavailable', 'Domain service unavailable', array('status' => 503));
                }
                return rest_ensure_response(json_decode(wp_remote_retrieve_body($reply), true));
            },
        ));
    }
    foreach (array('/me/shopping-cart/(?P<scope>no-site|[0-9]+)', '/domain-checkout-result') as $route) {
        register_rest_route('ltb-wpcom/v1', $route, array(
            'methods' => WP_REST_Server::CREATABLE,
            'permission_callback' => function () {
                return current_user_can('manage_options');
            },
            'callback' => function (WP_REST_Request $request) {
                $scope = $request->get_param('scope');
                $path = $scope === null ? '/domain-checkout-result' : '/me/shopping-cart/' . $scope;
                $reply = wp_remote_post('http://127.0.0.1:__FIXTURE_PORT__/rest/v1.1' . $path, array(
                    'timeout' => 5,
                    'redirection' => 0,
                    'headers' => array('Content-Type' => 'application/json'),
                    'body' => $request->get_body(),
                ));
                if (is_wp_error($reply) || wp_remote_retrieve_response_code($reply) !== 200) {
                    return new WP_Error('domain_service_unavailable', 'Domain service unavailable', array('status' => 503));
                }
                return rest_ensure_response(json_decode(wp_remote_retrieve_body($reply), true));
            },
        ));
    }
});
