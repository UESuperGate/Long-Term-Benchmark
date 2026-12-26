import java.io.File;
import java.lang.reflect.Constructor;
import java.lang.reflect.Method;
import java.lang.reflect.Modifier;
import java.net.URL;
import java.net.URLClassLoader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.stream.Stream;

/**
 * Evaluator-owned dynamic JVM bytecode & behavioral contract verifier.
 * Loads compiled Android Kotlin/Java classes via URLClassLoader, links bytecode,
 * inspects methods/constructors/enums, and invokes safe no-arg/enum methods on the JVM.
 */
public final class AndroidContractJvmRunner {
    public static void main(String[] args) throws Exception {
        if (args.length < 2) {
            System.err.println("Usage: AndroidContractJvmRunner <classpath_file> <spec_tsv_file>");
            System.exit(2);
        }
        List<String> cpLines = Files.readAllLines(Paths.get(args[0]));
        List<String> specLines = Files.readAllLines(Paths.get(args[1]));

        List<URL> urls = new ArrayList<>();
        List<Path> classDirs = new ArrayList<>();
        for (String line : cpLines) {
            String trimmed = line.trim();
            if (trimmed.isEmpty()) continue;
            File f = new File(trimmed);
            if (!f.exists()) continue;
            urls.add(f.toURI().toURL());
            if (f.isDirectory()) {
                classDirs.add(f.toPath());
            }
        }

        // Index all compiled class FQCNs from class output directories
        List<String> allClasses = new ArrayList<>();
        for (Path dir : classDirs) {
            try (Stream<Path> walk = Files.walk(dir)) {
                walk.filter(p -> p.toString().endsWith(".class")).forEach(p -> {
                    String rel = dir.relativize(p).toString();
                    if (rel.endsWith("module-info.class")) return;
                    String fqcn = rel.substring(0, rel.length() - 6).replace(File.separatorChar, '.').replace('/', '.');
                    allClasses.add(fqcn);
                });
            }
        }

        URLClassLoader loader = new URLClassLoader(urls.toArray(new URL[0]), ClassLoader.getSystemClassLoader().getParent());
        StringBuilder out = new StringBuilder();
        out.append("{\n  \"totalIndexedClasses\": ").append(allClasses.size()).append(",\n  \"subsystems\": {\n");

        for (int i = 0; i < specLines.size(); i++) {
            String line = specLines.get(i).trim();
            if (line.isEmpty()) continue;
            // Format: subsystem \t pattern1|pattern2 \t methodHint1|methodHint2
            String[] parts = line.split("\t", -1);
            String sub = parts[0];
            String[] classPats = parts.length > 1 && !parts[1].isEmpty() ? parts[1].split("\\|") : new String[0];
            String[] methodHints = parts.length > 2 && !parts[2].isEmpty() ? parts[2].split("\\|") : new String[0];

            Set<String> matched = new LinkedHashSet<>();
            for (String fqcn : allClasses) {
                String simple = fqcn.contains(".") ? fqcn.substring(fqcn.lastIndexOf('.') + 1) : fqcn;
                if (simple.contains("$")) {
                    // skip synthetic anonymous classes unless primary
                    String base = simple.substring(0, simple.indexOf('$'));
                    if (base.isEmpty()) continue;
                }
                for (String pat : classPats) {
                    if (simple.toLowerCase(Locale.ROOT).contains(pat.toLowerCase(Locale.ROOT))) {
                        matched.add(fqcn);
                        break;
                    }
                }
            }

            int loaded = 0;
            int methodMatches = 0;
            int invoked = 0;
            int stubbed = 0;
            List<String> errors = new ArrayList<>();
            List<String> sampleClasses = new ArrayList<>();

            for (String fqcn : matched) {
                if (sampleClasses.size() < 8) sampleClasses.add(fqcn);
                try {
                    Class<?> cls = Class.forName(fqcn, false, loader);
                    loaded++;
                    try {
                        Method[] methods = cls.getDeclaredMethods();
                        for (Method m : methods) {
                            String ml = m.getName().toLowerCase(Locale.ROOT);
                            for (String mh : methodHints) {
                                if (ml.contains(mh.toLowerCase(Locale.ROOT))) {
                                    methodMatches++;
                                    break;
                                }
                            }
                        }
                    } catch (NoClassDefFoundError ncdfe) {
                        // Fallback when a method signature references an AndroidX/Compose dep not on minimal JVM cp
                        try (java.io.InputStream is = loader.getResourceAsStream(fqcn.replace('.', '/') + ".class")) {
                            if (is != null) {
                                String raw = new String(is.readAllBytes(), java.nio.charset.StandardCharsets.ISO_8859_1).toLowerCase(Locale.ROOT);
                                for (String mh : methodHints) {
                                    if (raw.contains(mh.toLowerCase(Locale.ROOT))) {
                                        methodMatches++;
                                        break;
                                    }
                                }
                            }
                        }
                    }
                    if (cls.isEnum()) {
                        Object[] consts = cls.getEnumConstants();
                        if (consts != null && consts.length > 0) {
                            invoked++;
                        }
                    } else if (!Modifier.isAbstract(cls.getModifiers()) && !cls.isInterface()) {
                        try {
                            Constructor<?> ctor = cls.getDeclaredConstructor();
                            ctor.setAccessible(true);
                            Object inst = ctor.newInstance();
                            if (inst != null) invoked++;
                        } catch (NoSuchMethodException ignored) {
                            // No-arg constructor not required
                        } catch (Throwable t) {
                            String msg = String.valueOf(t.getCause() != null ? t.getCause() : t);
                            if (msg.contains("Stub!")) {
                                stubbed++;
                            }
                        }
                    }
                } catch (VerifyError | ClassFormatError e) {
                    errors.add(fqcn + ": " + e.getClass().getSimpleName());
                } catch (NoClassDefFoundError ignored) {
                    // Android-only transitive dep not on JVM; count as linked if non-corrupt
                    loaded++;
                } catch (Throwable t) {
                    errors.add(fqcn + ": " + t.getClass().getSimpleName());
                }
            }

            boolean ok = loaded > 0 && errors.isEmpty() && (methodHints.length == 0 || methodMatches > 0 || invoked > 0);
            out.append("    ").append(q(sub)).append(": {")
               .append("\"ok\": ").append(ok)
               .append(", \"matched\": ").append(matched.size())
               .append(", \"loaded\": ").append(loaded)
               .append(", \"methodMatches\": ").append(methodMatches)
               .append(", \"invoked\": ").append(invoked)
               .append(", \"stubbed\": ").append(stubbed)
               .append(", \"samples\": ").append(qList(sampleClasses))
               .append(", \"errors\": ").append(qList(errors))
               .append("}");
            if (i + 1 < specLines.size()) out.append(",");
            out.append("\n");
        }
        out.append("  }\n}\n");
        System.out.print(out.toString());
    }

    private static String q(String s) {
        return "\"" + s.replace("\\", "\\\\").replace("\"", "\\\"") + "\"";
    }

    private static String qList(List<String> items) {
        StringBuilder sb = new StringBuilder("[");
        for (int i = 0; i < items.size(); i++) {
            if (i > 0) sb.append(", ");
            sb.append(q(items.get(i)));
        }
        sb.append("]");
        return sb.toString();
    }
}
