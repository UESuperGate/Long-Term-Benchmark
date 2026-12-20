/* Transport adapter only. All cookie parsing/policy/storage remains original
 * Android libcore + FluxC + the pinned real OkHttp/JavaNetCookieJar binaries.
 */
import java.net.HttpCookie;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import okhttp3.Cookie;
import okhttp3.Headers;
import okhttp3.HttpUrl;
import okhttp3.JavaNetCookieJar;
import org.wordpress.android.fluxc.network.OpenJdkCookieManager;
import org.teavm.jso.JSExport;

public final class WordPressCookieJar {
    private static final class Entry {
        final OpenJdkCookieManager manager=new OpenJdkCookieManager();
        final JavaNetCookieJar jar=new JavaNetCookieJar(manager);
    }
    private static final Map<Integer,Entry> entries=new HashMap<>();
    private static int next=1;
    private static Entry entry(int handle){
        Entry value=entries.get(handle);if(value==null)throw new IllegalArgumentException("Cookie session is closed");return value;
    }
    @JSExport public static int wordPressCookieCreate(){int handle=next++;entries.put(handle,new Entry());return handle;}
    @JSExport public static void wordPressCookieReceive(int handle,String url,String setCookie){
        HttpUrl origin=HttpUrl.get(url);
        // This is the exact real-Android component call path, including the
        // original OkHttp parseAll and JavaNetCookieJar saveFromResponse.
        entry(handle).jar.saveFromResponse(origin,Cookie.parseAll(origin,new Headers.Builder().add("Set-Cookie",setCookie).build()));
    }
    @JSExport public static String wordPressCookieHeader(int handle,String url){
        List<String> pairs=new ArrayList<>();
        for(Cookie cookie:entry(handle).jar.loadForRequest(HttpUrl.get(url)))pairs.add(cookie.name()+"="+cookie.value());
        return String.join("; ",pairs);
    }
    @JSExport public static void wordPressCookieClear(int handle){entry(handle).manager.getCookieStore().removeAll();}
    @JSExport public static void wordPressCookieDestroy(int handle){entries.remove(handle);}
    // Read-only storage diagnostics for the existing Android16stage anchor.
    // This serializer never participates in cookie policy/header generation.
    private static String quote(String value){
        if(value==null)return "null";StringBuilder out=new StringBuilder("\"");
        for(int i=0;i<value.length();i++){
            char c=value.charAt(i);
            if(c=='"'||c=='\\')out.append('\\').append(c);
            else if(c<32){String hex=Integer.toHexString(c);out.append("\\u");for(int n=hex.length();n<4;n++)out.append('0');out.append(hex);}
            else out.append(c);
        }return out.append('"').toString();
    }
    @JSExport public static String wordPressCookieInspect(int handle){
        StringBuilder out=new StringBuilder("[");boolean comma=false;
        for(HttpCookie cookie:entry(handle).manager.getCookieStore().getCookies()){
            if(comma)out.append(',');comma=true;
            out.append("{\"serialized\":").append(quote(cookie.toString()))
                .append(",\"secure\":").append(cookie.getSecure()).append(",\"httpOnly\":").append(cookie.isHttpOnly())
                .append(",\"domain\":").append(quote(cookie.getDomain())).append(",\"path\":").append(quote(cookie.getPath()))
                .append(",\"version\":").append(cookie.getVersion()).append(",\"expired\":").append(cookie.hasExpired()).append('}');
        }return out.append(']').toString();
    }
    public static void main(String[] args){}
}
