import java.nio.charset.StandardCharsets;
import java.text.Bidi;
import java.util.Base64;

public final class ReaderBodyReference {
    public static void main(String[] args) {
        String[] contents={"", "<p>Ordinary <b>body</b></p>",
            "<p>שלום</p>", "<p>English العربية and 123</p>",
            "<div class=\"tiled-gallery \" style=\"background-color: red; color: blue;\"><div class='gallery-row '><img src='https://media.example/a'></div></div>",
            "<pre>long\ncode</pre><iframe src='http://video.example/a'></iframe><script>support()</script>",
            "<p>background-color : red; </p><div class='gallery-group  '>x</div><div class='tiled-gallery-item '>y</div>",
            "a\u0085background-color: red\u2028green;\u00a0z\n<div class='tiled-gallery\u2003 '>wide</div>"};
        for(String content:contents) for(int mode=0;mode<8;mode++) {
            Bidi bidi=new Bidi(content,Bidi.DIRECTION_DEFAULT_LEFT_TO_RIGHT);
            boolean rtl=bidi.isRightToLeft()||bidi.isMixed();
            boolean gallery=(mode&1)!=0,wide=(mode&2)!=0,sans=(mode&4)!=0;
            String html=WordPressReaderBody.wordPressReaderBodyShell(content,
                "https://wordpress.com/calypso/reader-mobile.css?timestamp=0",rtl,gallery,wide,sans,
                16,"#111111","#222222","#eeeeee","#bbbbbb","#999999","#2271b1",
                "https://public.example/one.js\nhttps://public.example/two.js");
            System.out.println(encode(content)+"\t"+rtl+"\t"+gallery+"\t"+wide+"\t"+sans+"\t"+encode(html));
        }
    }
    private static String encode(String value){return Base64.getEncoder().encodeToString(value.getBytes(StandardCharsets.UTF_8));}
}
