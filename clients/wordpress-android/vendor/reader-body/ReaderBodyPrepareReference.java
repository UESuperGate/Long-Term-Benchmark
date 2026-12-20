import java.nio.file.Files;
import java.nio.file.Paths;
import java.util.Base64;
public final class ReaderBodyPrepareReference {
    public static void main(String[] args) throws Exception {
        for(String line:Files.readAllLines(Paths.get(args[0]))) {
            String content=decode(line);
            System.out.println(encode(args.length>1&&args[1].equals("decode")?org.apache.commons.text.StringEscapeUtils.unescapeHtml4(content):WordPressReaderBody.wordPressReaderPrepareBody(content)));
        }
    }
    private static String decode(String value) {
        byte[] data=Base64.getDecoder().decode(value);char[] chars=new char[data.length/2];
        for(int i=0;i<chars.length;i++)chars[i]=(char)((data[2*i]&255)|((data[2*i+1]&255)<<8));
        return new String(chars);
    }
    private static String encode(String value) {
        byte[] data=new byte[value.length()*2];
        for(int i=0;i<value.length();i++){data[2*i]=(byte)value.charAt(i);data[2*i+1]=(byte)(value.charAt(i)>>>8);}
        return Base64.getEncoder().encodeToString(data);
    }
}
