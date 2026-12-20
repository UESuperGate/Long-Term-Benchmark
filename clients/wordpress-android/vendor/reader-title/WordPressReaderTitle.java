/*
 * Text projection of Android17 HtmlToSpannedConverter, Apache-2.0.
 * Android text layout/span drawing is unobserved by ReaderPost's toString().
 * The complete original Android TagSoup scanner/parser/schema and original
 * CommonsText1.10 unescaper are retained; no regex or HTML5 tree substitute.
 * See provenance/README and packaged upstream notices.
 */
import java.io.StringReader;
import java.util.ArrayDeque;
import org.apache.commons.text.StringEscapeUtils;
import org.ccil.cowan.tagsoup.HTMLSchema;
import org.ccil.cowan.tagsoup.Parser;
import org.teavm.jso.JSExport;
import org.xml.sax.Attributes;
import org.xml.sax.InputSource;
import org.xml.sax.helpers.DefaultHandler;

public final class WordPressReaderTitle {
    // Android Html.HtmlParser uses one schema shared across conversions.
    private static final HTMLSchema SCHEMA = new HTMLSchema();

    @JSExport
    public static String wordPressReaderTitleText(String raw) {
        String title = raw == null ? "" : StringEscapeUtils.unescapeHtml4(raw);
        // ReaderPost.fromJson conditionally strips markup; unlike Stats it
        // must not run a second entity pass for ordinary titles without tags.
        if (title.isEmpty() || !title.contains("<") || !title.contains(">")) {
            return title;
        }
        try {
            Parser parser = new Parser();
            parser.setProperty(Parser.schemaProperty, SCHEMA);
            TextProjection output = new TextProjection();
            parser.setContentHandler(output);
            parser.parse(new InputSource(new StringReader(title)));
            return output.text.toString().trim();
        } catch (Exception error) {
            throw new IllegalArgumentException("Could not render Reader title", error);
        }
    }

    private static final class TextProjection extends DefaultHandler {
        private final StringBuilder text = new StringBuilder();
        private final ArrayDeque<Integer> newlines = new ArrayDeque<>();

        private boolean block(String tag) {
            return tag.equalsIgnoreCase("p") || tag.equalsIgnoreCase("ul")
                    || tag.equalsIgnoreCase("li") || tag.equalsIgnoreCase("div")
                    || tag.equalsIgnoreCase("blockquote")
                    || (tag.length() == 2 && Character.toLowerCase(tag.charAt(0)) == 'h'
                    && tag.charAt(1) >= '1' && tag.charAt(1) <= '6');
        }

        private void appendNewlines(int minimum) {
            if (text.length() == 0) {
                return;
            }
            int existing = 0;
            for (int index = text.length() - 1; index >= 0 && text.charAt(index) == '\n'; index--) {
                existing++;
            }
            for (int index = existing; index < minimum; index++) {
                text.append('\n');
            }
        }

        @Override
        public void startElement(String uri, String tag, String qName, Attributes attributes) {
            if (block(tag)) {
                // Legacy flags0 uses two newlines for every supported block.
                appendNewlines(2);
                newlines.addLast(2);
            } else if (tag.equalsIgnoreCase("img")) {
                // Null ImageGetter inserts an ImageSpan on this exact character;
                // ReaderPost immediately discards its drawing span via toString.
                text.append('\ufffc');
            }
        }

        @Override
        public void endElement(String uri, String tag, String qName) {
            if (tag.equalsIgnoreCase("br")) {
                text.append('\n');
            } else if (block(tag) && !newlines.isEmpty()) {
                appendNewlines(newlines.removeLast());
            }
        }

        @Override
        public void characters(char[] chars, int start, int length) {
            // Exact observable HtmlToSpannedConverter.characters policy:
            // only space/LF coalesce; tabs, NBSP and soft hyphens are preserved.
            for (int index = start; index < start + length; index++) {
                char value = chars[index];
                if (value == ' ' || value == '\n') {
                    char previous = text.length() == 0 ? '\n' : text.charAt(text.length() - 1);
                    if (previous != ' ' && previous != '\n') {
                        text.append(' ');
                    }
                } else {
                    text.append(value);
                }
            }
        }
    }
}
