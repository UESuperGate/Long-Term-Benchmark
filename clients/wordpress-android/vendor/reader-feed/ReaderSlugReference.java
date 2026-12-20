import java.nio.file.*;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
public final class ReaderSlugReference {
 public static void main(String[] args)throws Exception {
  for(String line:Files.readAllLines(Path.of(args[0]),StandardCharsets.US_ASCII)){
   byte[] bytes=Base64.getDecoder().decode(line);char[] chars=new char[bytes.length/2];
   for(int i=0;i<chars.length;i++)chars[i]=(char)((bytes[i*2]&255)|((bytes[i*2+1]&255)<<8));
   String input=new String(chars);
   String output=WordPressReaderSlug.sanitizeWithDashes(input);
   byte[] encoded=new byte[output.length()*2];for(int i=0;i<output.length();i++){encoded[i*2]=(byte)output.charAt(i);encoded[i*2+1]=(byte)(output.charAt(i)>>>8);}
   System.out.println(Base64.getEncoder().encodeToString(encoded));
  }
 }
}
