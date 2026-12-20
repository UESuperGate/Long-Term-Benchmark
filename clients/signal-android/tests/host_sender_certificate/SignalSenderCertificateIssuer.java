package org.longterm.fixture;
import java.util.Base64;
import java.util.Optional;
import java.util.UUID;
import org.signal.libsignal.protocol.ecc.ECPrivateKey;
import org.signal.libsignal.protocol.ecc.ECPublicKey;
import org.signal.libsignal.metadata.certificate.ServerCertificate;
import org.signal.libsignal.metadata.certificate.SenderCertificate;
import org.signal.libsignal.metadata.certificate.CertificateValidator;
import org.signal.libsignal.metadata.certificate.InvalidCertificateException;

/** All signatures and validation use the unmodified official same-version JNI. */
public final class SignalSenderCertificateIssuer {
  private static void check(boolean value) { if (!value) throw new AssertionError("Certificate fixture contract"); }
  private static String b64(byte[] bytes) { return Base64.getEncoder().encodeToString(bytes); }
  private static boolean rejects(CertificateValidator verifier, SenderCertificate value, long time) {
    try { verifier.validate(value,time); return false; } catch (InvalidCertificateException expected) { return true; }
  }
  public static void main(String[] args) {
    try {
      if (args.length==1 && args[0].equals("--wait-for-registration")) {
        // Reserve/load the real JNI before both mobile VMs consume memory.
        // Only public account fields arrive later; no private key is persisted.
        ECPrivateKey.generate().publicKey().serialize();
        System.out.println("LTB_CERTIFICATE_READY"); System.out.flush();
        String line=new java.io.BufferedReader(new java.io.InputStreamReader(System.in,java.nio.charset.StandardCharsets.UTF_8)).readLine();
        check(line!=null && line.length()<=4096);
        args=line.split("\\t",-1);
      }
      check(args.length==4);
      String account=args[0],number=args[1],identityText=args[2];
      check(UUID.fromString(account).toString().equals(account) && number.matches("\\+[1-9][0-9]{7,14}"));
      byte[] identity=Base64.getDecoder().decode(identityText); check(identity.length==33 && identity[0]==5);
      long expiry=Long.parseLong(args[3]),now=System.currentTimeMillis();check(expiry>now && expiry-now<=3L*86400000);
      ECPrivateKey root=ECPrivateKey.generate(),signer=ECPrivateKey.generate();
      ServerCertificate server=new ServerCertificate(root,1,signer.publicKey());
      CertificateValidator verifier=new CertificateValidator(root.publicKey());verifier.validate(server);
      ECPublicKey publicIdentity=new ECPublicKey(identity);
      SenderCertificate full=server.issue(signer,account,Optional.of(number),1,publicIdentity,expiry);
      SenderCertificate privateNumber=server.issue(signer,account,Optional.empty(),1,publicIdentity,expiry);
      verifier.validate(full,now);verifier.validate(privateNumber,now);
      check(full.getSenderUuid().equals(account) && full.getSenderDeviceId()==1 && full.getExpiration()==expiry);
      check(java.util.Arrays.equals(full.getKey().serialize(),identity) && full.getSenderE164().get().equals(number));
      check(privateNumber.getSenderE164().isEmpty());
      check(rejects(new CertificateValidator(ECPrivateKey.generate().publicKey()),full,now));
      check(rejects(verifier,full,expiry+1));
      byte[] bad=full.getSerialized().clone();bad[bad.length-1]^=1;boolean rejected;
      try { rejected=rejects(verifier,new SenderCertificate(bad),now); } catch (InvalidCertificateException expected) { rejected=true; }
      check(rejected);
      String json="{\"passed\":true,\"mode\":\"issue\",\"cryptoImplementation\":\"official-same-version-sdk-Windows-JNI\","
        +"\"account\":\""+account+"\",\"number\":\""+number+"\",\"identityPublicKey\":\""+identityText+"\",\"expirationMs\":"+expiry+","
        +"\"rootPublicKey\":\""+b64(root.publicKey().serialize())+"\",\"serverCertificate\":\""+b64(server.getSerialized())+"\","
        +"\"senderCertificate\":\""+b64(full.getSerialized())+"\",\"senderCertificateAciOnly\":\""+b64(privateNumber.getSerialized())+"\","
        +"\"serverChainValidated\":true,\"validChainsValidated\":true,\"wrongRootRejected\":true,\"expiredRejected\":true,\"tamperRejected\":true,\"identityFieldsReadBack\":true}";
      System.out.println("LTB_CERTIFICATE_RESULT "+json);
    } catch (Throwable error) {
      System.out.println("LTB_CERTIFICATE_RESULT {\"passed\":false,\"errorType\":\""+error.getClass().getName()+"\"}");
      System.exit(1);
    }
  }
}
