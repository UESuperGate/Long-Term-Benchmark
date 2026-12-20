import java.io.File;
import java.net.URL;
import java.net.URLClassLoader;
import java.util.Arrays;
import org.teavm.backend.javascript.JSModuleType;
import org.teavm.diagnostics.Problem;
import org.teavm.tooling.ConsoleTeaVMToolLog;
import org.teavm.tooling.TeaVMTargetType;
import org.teavm.tooling.TeaVMTool;
import org.teavm.vm.TeaVMOptimizationLevel;

public final class CompileWordPressCookie {
    public static void main(String[] args) throws Exception {
        URL[] classpath = new URL[args.length - 1];
        for (int index = 1; index < args.length; index++) {
            classpath[index - 1] = new File(args[index]).toURI().toURL();
        }
        TeaVMTool tool = new TeaVMTool();
        tool.setClassLoader(new URLClassLoader(classpath, CompileWordPressCookie.class.getClassLoader()) {
            @Override
            public URL getResource(String name) {
                // Resolve this conversion's scoped classlib corrections first.
                if ((name.startsWith("java/net/Cookie") || name.startsWith("java/net/HttpCookie") || name.startsWith("java/net/InMemoryCookieStore") || name.startsWith("libcore/net/http/HttpDate") || name.startsWith("dalvik/system/VMRuntime") || name.startsWith("android/compat/annotation/UnsupportedAppUsage") || name.startsWith("org/teavm/classlib/java/util/regex/TCharClass")
                        || name.startsWith("org/teavm/classlib/java/net/TURIEncoderDecoder")) && name.endsWith(".class")) {
                    URL own = findResource(name);
                    if (own != null) {
                        return own;
                    }
                }
                return super.getResource(name);
            }
        });
        tool.setTargetType(TeaVMTargetType.JAVASCRIPT);
        tool.setJsModuleType(JSModuleType.ES2015);
        tool.setMainClass("WordPressCookieJar");
        tool.setTargetDirectory(new File(args[0]));
        tool.setTargetFileName("WordPressCookieJar.js");
        tool.setOptimizationLevel(TeaVMOptimizationLevel.SIMPLE);
        tool.setDebugInformationGenerated(false);
        tool.setSourceMapsFileGenerated(true);
        tool.setIncremental(false);
        tool.setLog(new ConsoleTeaVMToolLog(false));
        tool.generate();
        for (Problem problem : tool.getProblemProvider().getProblems()) {
            System.out.println(problem.getSeverity() + ": " + problem.getText() + " "
                    + Arrays.toString(problem.getParams()) + " at "
                    + (problem.getLocation() != null ? problem.getLocation().getMethod() : "unknown"));
        }
        if (!tool.getProblemProvider().getSevereProblems().isEmpty()) {
            throw new IllegalStateException("Reader body conversion has unresolved TeaVM errors");
        }
    }
}
