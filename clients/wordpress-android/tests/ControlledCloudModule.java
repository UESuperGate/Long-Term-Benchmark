package org.wordpress.android.modules;

import java.io.IOException;
import javax.inject.Named;

import dagger.Module;
import dagger.Provides;
import dagger.hilt.InstallIn;
import dagger.hilt.components.SingletonComponent;
import dagger.multibindings.IntoSet;
import okhttp3.HttpUrl;
import okhttp3.Interceptor;
import okhttp3.Request;

/** Installed only in a disposable Jetpack Wasabi debug checkout. */
@Module
@InstallIn(SingletonComponent.class)
public final class ControlledCloudModule {
    private static final int PORT = 18779;

    @Provides @IntoSet @Named("interceptors")
    public static Interceptor redirectControlledCloud() {
        return chain -> {
            Request request = chain.request();
            HttpUrl url = request.url();
            if (url.isHttps() && url.port() == 443
                    && ("public-api.wordpress.com".equals(url.host()) || "wordpress.com".equals(url.host()))) {
                HttpUrl target = url.newBuilder().scheme("http").host("127.0.0.1").port(PORT).build();
                return chain.proceed(request.newBuilder().url(target).removeHeader("Cookie").build());
            }
            String auth = request.header("Authorization");
            if (auth != null && auth.startsWith("Bearer ltb-domain-")) {
                throw new IOException("The local account token is scoped to the domain test service");
            }
            return chain.proceed(request);
        };
    }
}
