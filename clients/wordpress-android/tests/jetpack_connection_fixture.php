<?php
// Installed temporarily on the private benchmark WordPress instance.
add_action('rest_api_init', function () {
    register_rest_route('jetpack/v4', '/connection/data', array(
        'methods' => WP_REST_Server::READABLE,
        'permission_callback' => function () {
            return current_user_can('manage_options');
        },
        'callback' => function () {
            $reply = wp_remote_get('http://127.0.0.1:__FIXTURE_PORT__/wp-json/jetpack/v4/connection/data', array(
                'timeout' => 5,
                'redirection' => 0,
            ));
            if (is_wp_error($reply) || wp_remote_retrieve_response_code($reply) !== 200) {
                return new WP_Error('fixture_unavailable', 'Connection service unavailable', array('status' => 503));
            }
            $body = json_decode(wp_remote_retrieve_body($reply), true);
            if (!is_array($body) || !isset($body['currentUser'])) {
                return new WP_Error('invalid_fixture', 'Invalid connection data', array('status' => 502));
            }
            return rest_ensure_response($body);
        },
    ));
});
