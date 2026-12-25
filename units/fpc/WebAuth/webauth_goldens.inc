{ requests 2.34.2, oauthlib 4.0.1, botocore 1.45.8, written by src/webauth_goldens.py }
const
  NOW = 1440938160;
  BASIC = 'Basic QWxhZGRpbjpvcGVuOiBzZXNhbWU=';
  DIGESTS: array[0..5, 0..4] of string = (
    ('Digest realm="testrealm@host.com", nonce="dcd98b7102dd2f0e' +
      '8b11d0f600bfb0c093", opaque="5ccc", qop="auth,auth-int"',
      'GET',
      '/dir/index.html',
      '262c7da2a702f66b7b232ae0e7c06a89',
      'ccc22babfb07f630'),
    ('Digest realm="a \"b\" c", nonce="dcd98b7102dd2f0e8b11d0f60' +
      '0bfb0c093", opaque="5ccc", algorithm=MD5, qop="auth"',
      'POST',
      '/x?a=1&b=%20',
      '9ede728aeadbcbaa59cbcc44f118dcf8',
      'ccc22babfb07f630'),
    ('Digest realm="r", nonce="dcd98b7102dd2f0e8b11d0f600bfb0c09' +
      '3", opaque="5ccc", algorithm=MD5',
      'GET',
      '/',
      'b4400e725101ac0558f9c86282f65503',
      ''),
    ('Digest realm="r", nonce="dcd98b7102dd2f0e8b11d0f600bfb0c09' +
      '3", opaque="5ccc", algorithm=SHA, qop="auth"',
      'PUT',
      '/a%20b',
      '01654790e81e70e5d4964b12e7ac964188f5d932',
      'ccc22babfb07f630'),
    ('Digest realm="r", nonce="dcd98b7102dd2f0e8b11d0f600bfb0c09' +
      '3", opaque="5ccc", algorithm=SHA-256, qop="auth"',
      'GET',
      '/',
      '81c3080ee001027802982abccda0abbd258d9ba98d0530ed6f2ee7e08c' +
      '14b9ee',
      'ccc22babfb07f630'),
    ('Digest realm="r", nonce="dcd98b7102dd2f0e8b11d0f600bfb0c09' +
      '3", opaque="5ccc", algorithm=SHA-512, qop="auth"',
      'GET',
      '/',
      'd233a499f90936aa03a98cbf5b496dc99dc751e6b61ef3adafc6d9545f' +
      '3657acb1d8e07cdcf68609b30c72eb7c65360f7673c7e81af74e2104c5' +
      '3b821679b9cb',
      'ccc22babfb07f630'));
  OAUTH1S: array[0..5, 0..5] of string = (
    ('GET',
      'http://photos.example.net/photos?file=vacation.jpg&size=or' +
      'iginal',
      '',
      'yes',
      'HMAC-SHA1',
      'oauth_consumer_key="key%261"&oauth_nonce="4572616e48616d6d' +
      '65724c61686176"&oauth_signature="kF1pyLjkIlBPLiFroZNt0wf7d' +
      'U0%3D"&oauth_signature_method="HMAC-SHA1"&oauth_timestamp=' +
      '"1440938160"&oauth_token="tok"&oauth_verifier="v"&oauth_ve' +
      'rsion="1.0"'),
    ('POST',
      'https://api.example.com:443/1/update.json',
      'status=Hello+Ladies+%2B+Gentlemen%2C+a+signed+OAuth+reques' +
      't%21&b=~',
      'yes',
      'HMAC-SHA1',
      'oauth_consumer_key="key%261"&oauth_nonce="4572616e48616d6d' +
      '65724c61686176"&oauth_signature="gkc125Pb5m0j0cqywfVYsOqN5' +
      '8U%3D"&oauth_signature_method="HMAC-SHA1"&oauth_timestamp=' +
      '"1440938160"&oauth_token="tok"&oauth_verifier="v"&oauth_ve' +
      'rsion="1.0"'),
    ('GET',
      'HTTP://Example.com:80/r%20v/X?id=123&b5=%3D%253D&a3=a&c%40' +
      '=&a2=r%20b&a3=2+q',
      '',
      'yes',
      'HMAC-SHA256',
      'oauth_consumer_key="key%261"&oauth_nonce="4572616e48616d6d' +
      '65724c61686176"&oauth_signature="foYD9mjAVMIRRXe%2BjgIzxFK' +
      'yGYGz2hQIgxOhUclAPwU%3D"&oauth_signature_method="HMAC-SHA2' +
      '56"&oauth_timestamp="1440938160"&oauth_token="tok"&oauth_v' +
      'erifier="v"&oauth_version="1.0"'),
    ('POST',
      'https://x.org',
      '',
      '',
      'HMAC-SHA1',
      'oauth_callback="https%3A%2F%2Fme.org%2Fback%3Fx%3D1"&oauth' +
      '_consumer_key="key%261"&oauth_nonce="4572616e48616d6d65724' +
      'c61686176"&oauth_signature="xipu6zQEgcSh1tOUHjvDBvEbgYc%3D' +
      '"&oauth_signature_method="HMAC-SHA1"&oauth_timestamp="1440' +
      '938160"&oauth_version="1.0"'),
    ('GET',
      'https://x.org/a/',
      '',
      '',
      'HMAC-SHA512',
      'oauth_callback="https%3A%2F%2Fme.org%2Fback%3Fx%3D1"&oauth' +
      '_consumer_key="key%261"&oauth_nonce="4572616e48616d6d65724' +
      'c61686176"&oauth_signature="NRZiQbGPYmr5jVprcC%2Fnk%2F7%2B' +
      '0pDP4%2F2TVnvrHVvmWJqmFdPswsMAGiPz8oxlSKDyIMlOsRtNxlt2T1is' +
      'cHbTaw%3D%3D"&oauth_signature_method="HMAC-SHA512"&oauth_t' +
      'imestamp="1440938160"&oauth_version="1.0"'),
    ('GET',
      'https://x.org/a/',
      '',
      'yes',
      'PLAINTEXT',
      'oauth_consumer_key="key%261"&oauth_nonce="4572616e48616d6d' +
      '65724c61686176"&oauth_signature="secret%252F2%26s%25203"&o' +
      'auth_signature_method="PLAINTEXT"&oauth_timestamp="1440938' +
      '160"&oauth_token="tok"&oauth_verifier="v"&oauth_version="1' +
      '.0"'));
  OAUTH2S: array[0..5, 0..1] of string = (
    ('url',
      'https://a.org/auth?response_type=code&client_id=id+1&redir' +
      'ect_uri=https%3A%2F%2Fme.org%2Fb%3Fc%3D1&scope=user+repo%3' +
      'Aread&state=s%26t'),
    ('pkce',
      'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM'),
    ('code',
      'grant_type=authorization_code&client_id=id+1&code=the%2Fco' +
      'de&redirect_uri=https%3A%2F%2Fme.org%2Fb'),
    ('client',
      'grant_type=client_credentials&scope=a+b'),
    ('password',
      'grant_type=password&username=u&password=p%26w&scope=a'),
    ('refresh',
      'grant_type=refresh_token&refresh_token=r%2Bt'));
  AWS: array[0..6, 0..7] of string = (
    ('iam',
      'GET',
      'https://iam.amazonaws.com/?Action=ListUsers&Version=2010-0' +
      '5-08',
      '{"Content-Type": "application/x-www-form-urlencoded; chars' +
      'et=utf-8"}',
      '',
      '',
      '0',
      'AWS4-HMAC-SHA256 Credential=AKIDEXAMPLE/20150830/eu-west-1' +
      '/iam/aws4_request, SignedHeaders=content-type;host;x-amz-d' +
      'ate, Signature=ba21f3b0b80b63c9cf687bc6956a496c6bff732bd50' +
      '0097120d410f606a9e578'),
    ('ec2',
      'POST',
      'https://ec2.eu-west-1.amazonaws.com/',
      '{"Content-Type": "application/x-www-form-urlencoded"}',
      'Action=DescribeVpcs&Version=2016-11-15',
      'tok/en==',
      '0',
      'AWS4-HMAC-SHA256 Credential=AKIDEXAMPLE/20150830/eu-west-1' +
      '/ec2/aws4_request, SignedHeaders=content-type;host;x-amz-d' +
      'ate;x-amz-security-token, Signature=e9874f4c7f39af83810ca2' +
      'e1784960da9029146cbd7e5a5a27dc30e58965bf6e'),
    ('dynamodb',
      'POST',
      'https://d.eu-west-1.amazonaws.com',
      '{"X-Amz-Target": "DynamoDB_20120810.ListTables", "Content-' +
      'Type": "application/x-amz-json-1.0", "My-Header": "  a   b' +
      ' c "}',
      '{}',
      '',
      '0',
      'AWS4-HMAC-SHA256 Credential=AKIDEXAMPLE/20150830/eu-west-1' +
      '/dynamodb/aws4_request, SignedHeaders=content-type;host;my' +
      '-header;x-amz-date;x-amz-target, Signature=bb49bceb5bf0680' +
      'd5e04cc21898bd5059afb084e03118f7a3eae3d92fc33ddf0'),
    ('execute-api',
      'GET',
      'https://x.org/a%20b/c/../d//e/?b=2&a=1&a=%C3%A9&c',
      '{}',
      '',
      '',
      '0',
      'AWS4-HMAC-SHA256 Credential=AKIDEXAMPLE/20150830/eu-west-1' +
      '/execute-api/aws4_request, SignedHeaders=host;x-amz-date, ' +
      'Signature=dbd4ef44e867107e86399bad5eb7bca1a6758491a80541df' +
      'c3bbb2aeb1ededd9'),
    ('s3',
      'PUT',
      'https://b.s3.amazonaws.com/a%20b//c.txt',
      '{}',
      'hello',
      '',
      '0',
      'AWS4-HMAC-SHA256 Credential=AKIDEXAMPLE/20150830/eu-west-1' +
      '/s3/aws4_request, SignedHeaders=host;x-amz-content-sha256;' +
      'x-amz-date, Signature=e70eac1d7266f38094f656632dbd49bd1468' +
      'e8016cb58fe021267d65a30f2501'),
    ('s3',
      'GET',
      'https://b.s3.amazonaws.com/x/y?versionId=3',
      '{}',
      '',
      '',
      '600',
      '4ebf5a1781e7f1e36618c8f247e48137905cf5fad0bee30622ee437eba' +
      'f42c24'),
    ('sts',
      'GET',
      'https://sts.amazonaws.com/?Action=GetCallerIdentity&Versio' +
      'n=2011-06-15',
      '{}',
      '',
      'tok/en==',
      '60',
      '5971ace1624d8791046463509c2ac2c3f951814312afa1d7cc301e15fb' +
      '68a035'));
