import unittest
from build_full_client_inventory import classify, module_for, unit_for, parse_manifest

class InventoryBoundaryTests(unittest.TestCase):
    def test_nonstandard_jni_is_production(self):
        path='app/jni/utils/FileUtils.cpp'
        self.assertEqual(classify(path),'production_source')
        self.assertEqual(module_for(path),'app')
    def test_test_and_build_code_do_not_inflate_product_scope(self):
        for path in ['app/src/androidTest/java/Test.kt','libraries/matrix/test/src/main/Test.kt','libs/mocks/src/main/Mock.java']:
            self.assertEqual(classify(path),'test_or_sample')
        self.assertEqual(classify('plugins/src/main/Plugin.kt'),'build_tool_source')
        self.assertEqual(classify('app/src/main/java/latest/Latest.kt'),'production_source')
    def test_flavor_and_native_dependencies_retained(self):
        self.assertEqual(classify('app/src/gplay/java/Push.kt'),'production_source')
        self.assertEqual(classify('app/jni/Android.mk'),'build_dependency_configuration')
        self.assertEqual(classify('enterprise','commit'),'submodule')
    def test_feature_packages_are_not_collapsed_into_application(self):
        self.assertEqual(unit_for('wordpress-android','WordPress/src/main/java/org/wordpress/android/ui/domains/Domain.kt'),'WordPress/ui/domains')
        self.assertEqual(unit_for('wikipedia-android','app/src/main/java/org/wikipedia/edit/Edit.kt'),'app/edit')
    def test_manifest_preserves_background_and_deeplink_surface(self):
        text='<manifest xmlns:android="http://schemas.android.com/apk/res/android"><uses-permission android:name="android.permission.CAMERA"/><application><service android:name=".Sync"/><activity android:name=".Main"><intent-filter><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent-filter></activity></application></manifest>'
        d=parse_manifest('app/src/main/AndroidManifest.xml',text)
        self.assertEqual(d['permissions'],['android.permission.CAMERA'])
        self.assertTrue(any(c['kind']=='service' and c['attributes']['android:name']=='.Sync' for c in d['components']))
        self.assertTrue(any('android.intent.action.VIEW' in c['intentActions'] for c in d['components']))

if __name__=='__main__':unittest.main()
