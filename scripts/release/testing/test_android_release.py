import importlib.util
import pathlib
import unittest
spec=importlib.util.spec_from_file_location('guard',pathlib.Path(__file__).resolve().parents[1]/'android_release.py')
guard=importlib.util.module_from_spec(spec);spec.loader.exec_module(guard)
class ApiConfigurationTest(unittest.TestCase):
 def test_public_https_is_explicit(self):self.assertEqual(guard.validate_api_url('https://app.example.com/api'),'https://app.example.com/api')
 def test_missing_and_http_are_rejected(self):
  for value in ['', 'http://app.example.com/api']:
   with self.subTest(value=value),self.assertRaises(ValueError):guard.validate_api_url(value)
 def test_loopback_and_private_are_rejected(self):
  for host in ['localhost','10.0.2.2','127.0.0.1','192.168.1.2','172.16.1.2','[::1]','device.local']:
   with self.subTest(host=host),self.assertRaises(ValueError):guard.validate_api_url('https://'+host+'/api')
 def test_credential_or_ambiguous_urls_are_rejected(self):
  for value in ['https://user:secret@app.example.com/api','https://app.example.com/api?x=1','https://app.example.com/api#f','https://app.example.com/','https://app.example.com:invalid/api']:
   with self.subTest(value=value),self.assertRaises(ValueError):guard.validate_api_url(value)
if __name__=='__main__':unittest.main()
