"""Explicit external metadata fixture for the frozen task04 Cafe/Café input.

Enabled only by an explicit optional gateway switch. This never mutates a wiki, client store,
project identity, title key, page ID or revision. Both clients receive the same
API JSON when a later controlled round explicitly enables this boundary.
"""
import json

def apply_cafe_variant(payload:bytes):
    value=json.loads(payload)
    pages=value.get('query',{}).get('pages',[]) if isinstance(value,dict) else []
    candidates=pages.values() if isinstance(pages,dict) else pages if isinstance(pages,list) else []
    changed=0
    for page in candidates:
        if not isinstance(page,dict) or page.get('title')!='Cafe':continue
        variants=page.get('varianttitles')
        if variants is None:variants={};page['varianttitles']=variants
        if not isinstance(variants,dict):raise ValueError('Invalid varianttitles fixture input')
        if variants.get('en')!='Caf\u00e9':variants['en']='Caf\u00e9';changed+=1
    return (json.dumps(value,ensure_ascii=False,separators=(',',':')).encode('utf8'),changed) if changed else (payload,0)
