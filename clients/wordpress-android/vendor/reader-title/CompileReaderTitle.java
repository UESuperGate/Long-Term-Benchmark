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

public final class CompileReaderTitle {
    public static void main(String[] args) throws Exception {
        URL[] classpath = new URL[args.length - 1];
        for (int index = 1; index < args.length; index++) {
            classpath[index - 1] = new File(args[index]).toURI().toURL();
        }
        TeaVMTool tool = new TeaVMTool();
        tool.setClassLoader(new URLClassLoader(classpath, CompileReaderTitle.class.getClassLoader()) {
            @Override
            public URL getResource(String name) {
                // Keep Android17's actual SAX exception instead of the host
                // JDK17 serialization-specific implementation.
                if (name.equals("org/xml/sax/SAXException.class")) {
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
        tool.setMainClass("WordPressReaderTitle");
        tool.setTargetDirectory(new File(args[0]));
        tool.setTargetFileName("WordPressReaderTitle.js");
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
            throw new IllegalStateException("Reader title conversion has unresolved TeaVM errors");
        }
    }
}
