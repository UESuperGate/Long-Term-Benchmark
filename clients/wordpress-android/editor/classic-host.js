// Host interface consumed by the unchanged Gutenberg Classic block.
// The actual editor, parsing, formatting and undo implementation is TinyMCE 4.9.11.
(function () {
  'use strict';
  window.wp = window.wp || {};
  window.wpEditorL10n = { tinymce: {
    baseURL: new URL('tinymce/', location.href).href.replace(/\/$/, ''), suffix: '.min',
    settings: {
      theme: 'modern', skin: 'lightgray', menubar: false, branding: false,
      plugins: 'lists link image media table paste hr charmap directionality textcolor colorpicker code',
      toolbar1: 'formatselect bold italic strikethrough bullist numlist blockquote alignleft aligncenter alignright link unlink',
      toolbar2: 'undo redo pastetext removeformat hr charmap outdent indent forecolor backcolor table ltr rtl code',
      convert_urls: false, entity_encoding: 'raw', browser_spellcheck: true,
      relative_urls: false, remove_script_host: false,
      extended_valid_elements: 'iframe[src|title|width|height|allow|allowfullscreen|loading]',
      invalid_elements: 'script,object,embed',
    }
  }};
  window.wp.oldEditor = {
    initialize(id, options) {
      if (!document.getElementById(id)) throw new Error('Classic editor element is missing');
      return window.tinymce.init(Object.assign({}, options.tinymce, { selector: '#' + id }));
    },
    remove(id) { const editor = window.tinymce.get(id); if (editor) editor.remove(); },
    getContent(id) { const editor = window.tinymce.get(id); if (!editor) throw new Error('Classic editor is not ready'); return editor.getContent(); }
  };
}());
