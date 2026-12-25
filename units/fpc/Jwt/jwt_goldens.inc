{ PyJWT 2.15.1, written by src/jwt_goldens.py }
const
  SECRET = 'a secret for the tests that is long enough: 64 bytes for HS5' +
    '12!!';
  CLAIMS = '{"sub": "andré", "n": 1, "x": 1.5, "list": [1, null, true], ' +
    '"o": {"a": "b/c"}, "exp": 2000000000}';
  KEY_RSA =
    '-----BEGIN PRIVATE KEY-----'#10 +
    'MIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQCpqmoyyX46' +
    'JkT4'#10 +
    'lD0gm2378nQVTir7clZ55FiwG27pk4PnSHo6u5SuAriaeYTgb3LvGsG3dkJJ' +
    'DmW5'#10 +
    'EfTUk0p1FluwuqmQfTHTRRa7AZGWWMfri0u/cGJWunmy8z2rXule3RB0C0QA' +
    'i0Wf'#10 +
    'VrBsISpT4YaMlO1NXGMuyIJdDAWxhmSds+1aEds+2wGHW8DjdANDPysZujQp' +
    'DB7y'#10 +
    'zlZlru5XVTkv+hKDpKPNFn2FJzvUoJ2ESgjUx6nHm5z8x5/7jguAnn6hiao2' +
    'salo'#10 +
    '10VrrQ4wO0Sa9aHTnRPtCPHtxE61wsaBL834KLUYXuZ8RJmXzA+9JgRLNKcc' +
    'kPH7'#10 +
    'IIRq3WubAgMBAAECggEAQYR0wQrtCxB3JtS7rClJNfcg249Vasby3NwQYWUe' +
    'leUo'#10 +
    'lPn4dVC1b+LOHZzacn6nD+0xrCJnI2YDYw2rkSEVqhRJsPvL+edWg8KUrf9D' +
    'lJ7R'#10 +
    'CMTAKfuAhgQ5daCXimM61C6iqWUmS918M7UaqI7AFScsOYJTBsIr7MdyC/NW' +
    'CYB+'#10 +
    'McPHN3u42h/MmmuaAOghWlkOuDSZWfL7tV2DYumA6/KfHtDJhOLxEUkd+6Wd' +
    '38Cm'#10 +
    'JEYCrPsOubluvPVHVUWPTUyiNgZPm4n2kviEMjbSH8gzUslHPWWgeotjlBbj' +
    'X67o'#10 +
    'YOZXYpUKQWJ1eZ6LsMUoHAG076OOAU62QTRq9cgYbQKBgQDjFNlSpjZMoqQ8' +
    'pHhl'#10 +
    'CoKbEasJqOMnZr+CPA3Gg+SX+rjynmrBTviH6g9QTBbUwUjKzviGUvBZQD8z' +
    '4fPB'#10 +
    'OkW2jr6hp1taiEHbtnR9iOVk9SMh/hVePbKOeJYZ5tHcIBwUyH8FT/xX/5lI' +
    'Ib/D'#10 +
    'zTM8HO99SYNfjNFQSdHrJ1Ex1wKBgQC/RbzCK8DO3vhdIOouuMTgJ49gKOZe' +
    'iv53'#10 +
    'vOfAltmouSmZhu8xv+YBg2IksVuGmNaOouLi51fum2snhs+t6VN+XU7AA8fF' +
    '+sNb'#10 +
    'Zs0k+N37k16hLdYXr/HgaEk09tfo5UnKyOS8CyetPkX2HZUaV2rgu+VpP4Yp' +
    'EcrQ'#10 +
    'UjqdGxMj3QKBgCAz/rXX2G95ySzIbkJ2ARuYn9bY2o3l5lbDyXhTkAF1jvDp' +
    'Ql5z'#10 +
    'oo8zxEQw5jP5zSblvxzdejROBiiHbJgEeYpwJ9yo7S2jkSNldpOu7Ekq8naJ' +
    'n+Ij'#10 +
    'gcTumOrHbw92hkT0Qf8w3qpkFwrBrn5IBXIK8HOmDzlnsO9f6KMeikc1AoGB' +
    'AIUN'#10 +
    'qOnVb9E4L8Lww5butx1Kx6TXrrDztWJryTcieJSzAWooADo2SHSjBWGK8qUl' +
    'qpMc'#10 +
    'YgH/dh6ohJjBYbSTy53qoH5X4t8ouj7ZuzjN2fVIJZqvfO+LWBGH2ez7DWSY' +
    'I4Xp'#10 +
    'y5u3kskjuZ0kJPVm/BUK/+H/636kPtY9bUKec+kNAoGAb8CNqfElKHX0v+1Y' +
    '/rmr'#10 +
    'uw1+PyMpAKkt0hSUFe/Mdyf2dTz8kK+4YFW2XpXIramXQNPIG7ZtXve7Byo8' +
    'xzpn'#10 +
    '4gylLZhJOafqEppgVgTqTkSZEKGFmQOlTkfB3VCApookmxQQ5wstCya5LsEc' +
    'aHqI'#10 +
    'rWUsJc+g0efG/IuuDMVn43E='#10 +
    '-----END PRIVATE KEY-----'#10 +
    '';
  PUB_RSA =
    '-----BEGIN PUBLIC KEY-----'#10 +
    'MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAqapqMsl+OiZE+JQ9' +
    'IJtt'#10 +
    '+/J0FU4q+3JWeeRYsBtu6ZOD50h6OruUrgK4mnmE4G9y7xrBt3ZCSQ5luRH0' +
    '1JNK'#10 +
    'dRZbsLqpkH0x00UWuwGRlljH64tLv3BiVrp5svM9q17pXt0QdAtEAItFn1aw' +
    'bCEq'#10 +
    'U+GGjJTtTVxjLsiCXQwFsYZknbPtWhHbPtsBh1vA43QDQz8rGbo0KQwe8s5W' +
    'Za7u'#10 +
    'V1U5L/oSg6SjzRZ9hSc71KCdhEoI1Mepx5uc/Mef+44LgJ5+oYmqNrGpaNdF' +
    'a60O'#10 +
    'MDtEmvWh050T7Qjx7cROtcLGgS/N+Ci1GF7mfESZl8wPvSYESzSnHJDx+yCE' +
    'at1r'#10 +
    'mwIDAQAB'#10 +
    '-----END PUBLIC KEY-----'#10 +
    '';
  JWK_RSA =
    '{"kty": "RSA", "n": "qapqMsl-OiZE-JQ9IJtt-_J0FU4q-3JWeeRYsBt' +
    'u6ZOD50h6OruUrgK4mnmE4G9y7xrBt3ZCSQ5luRH01JNKdRZbsLqpkH0x00U' +
    'WuwGRlljH64tLv3BiVrp5svM9q17pXt0QdAtEAItFn1awbCEqU-GGjJTtTVx' +
    'jLsiCXQwFsYZknbPtWhHbPtsBh1vA43QDQz8rGbo0KQwe8s5WZa7uV1U5L_o' +
    'Sg6SjzRZ9hSc71KCdhEoI1Mepx5uc_Mef-44LgJ5-oYmqNrGpaNdFa60OMDt' +
    'EmvWh050T7Qjx7cROtcLGgS_N-Ci1GF7mfESZl8wPvSYESzSnHJDx-yCEat1' +
    'rmw", "e": "AQAB"}';
  KEY_P256 =
    '-----BEGIN PRIVATE KEY-----'#10 +
    'MIGHAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBG0wawIBAQQgQGtvUNs6Rjef' +
    'Julk'#10 +
    '0T/9w71UJkREERCwhxzhfzuEpvWhRANCAATOgVdw5dmLLVcPrwHXRsAfIVef' +
    'yhHV'#10 +
    'rIl2XHeXfDPnJvfDnjC4zWU0C5dT4kLfFCZYVDIfFuGBZvKdfHAB0nLS'#10 +
    '-----END PRIVATE KEY-----'#10 +
    '';
  PUB_P256 =
    '-----BEGIN PUBLIC KEY-----'#10 +
    'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEzoFXcOXZiy1XD68B10bAHyFX' +
    'n8oR'#10 +
    '1ayJdlx3l3wz5yb3w54wuM1lNAuXU+JC3xQmWFQyHxbhgWbynXxwAdJy0g=='#10 +
    '-----END PUBLIC KEY-----'#10 +
    '';
  JWK_P256 =
    '{"kty": "EC", "crv": "P-256", "x": "zoFXcOXZiy1XD68B10bAHyFX' +
    'n8oR1ayJdlx3l3wz5yY", "y": "98OeMLjNZTQLl1PiQt8UJlhUMh8W4YFm' +
    '8p18cAHSctI"}';
  KEY_P384 =
    '-----BEGIN PRIVATE KEY-----'#10 +
    'MIG2AgEAMBAGByqGSM49AgEGBSuBBAAiBIGeMIGbAgEBBDDbbAULNqN4n/bN' +
    '1sYp'#10 +
    'oxWNADCni+p38FwaNmeVU+l4XpdsNDNVJTjDiO4sh9+cg4ehZANiAAQpOvUN' +
    'puxT'#10 +
    'R7kPz3pQsvaeoSE70cIM8E0SVUXEWMWaQU80xu2VLQd1UkhH1FWSAEqNYbJc' +
    'RMBw'#10 +
    '/wABBmZj4Ibk9WB9TceyLstpSSoMz5IimrjOoLnr5Ze/UeWrmPdYi1A='#10 +
    '-----END PRIVATE KEY-----'#10 +
    '';
  PUB_P384 =
    '-----BEGIN PUBLIC KEY-----'#10 +
    'MHYwEAYHKoZIzj0CAQYFK4EEACIDYgAEKTr1DabsU0e5D896ULL2nqEhO9HC' +
    'DPBN'#10 +
    'ElVFxFjFmkFPNMbtlS0HdVJIR9RVkgBKjWGyXETAcP8AAQZmY+CG5PVgfU3H' +
    'si7L'#10 +
    'aUkqDM+SIpq4zqC56+WXv1Hlq5j3WItQ'#10 +
    '-----END PUBLIC KEY-----'#10 +
    '';
  JWK_P384 =
    '{"kty": "EC", "crv": "P-384", "x": "KTr1DabsU0e5D896ULL2nqEh' +
    'O9HCDPBNElVFxFjFmkFPNMbtlS0HdVJIR9RVkgBK", "y": "jWGyXETAcP8' +
    'AAQZmY-CG5PVgfU3Hsi7LaUkqDM-SIpq4zqC56-WXv1Hlq5j3WItQ"}';
  KEY_P521 =
    '-----BEGIN PRIVATE KEY-----'#10 +
    'MIHuAgEAMBAGByqGSM49AgEGBSuBBAAjBIHWMIHTAgEBBEIB3z9yw6JUbiyt' +
    'qzGZ'#10 +
    'rwLkuukJQPgcT2xFeQTgFgvWeICsg9hK92uFbjt590o7A6v1T4RuL04Uy/+f' +
    'g6vO'#10 +
    'fKbwy2yhgYkDgYYABADK1pZ1CvNEAy3rrWCcb7AMaYWMIYdZ+ZlbvxqKCTst' +
    'zPUo'#10 +
    'qp1nLPCd7D8PpEwzCQSh+vB3fn7+Af0We6XByjoL2wGD1pEQGfuy0BhMbrt5' +
    '18ZK'#10 +
    'X1XSmG+UVJlx7kTVIElpjzRrlfznao6eUqF3+vgEaWR4JsohkGXzek1WTd7J' +
    'xicD'#10 +
    'nw=='#10 +
    '-----END PRIVATE KEY-----'#10 +
    '';
  PUB_P521 =
    '-----BEGIN PUBLIC KEY-----'#10 +
    'MIGbMBAGByqGSM49AgEGBSuBBAAjA4GGAAQAytaWdQrzRAMt661gnG+wDGmF' +
    'jCGH'#10 +
    'WfmZW78aigk7Lcz1KKqdZyzwnew/D6RMMwkEofrwd35+/gH9Fnulwco6C9sB' +
    'g9aR'#10 +
    'EBn7stAYTG67edfGSl9V0phvlFSZce5E1SBJaY80a5X852qOnlKhd/r4BGlk' +
    'eCbK'#10 +
    'IZBl83pNVk3eycYnA58='#10 +
    '-----END PUBLIC KEY-----'#10 +
    '';
  JWK_P521 =
    '{"kty": "EC", "crv": "P-521", "x": "AMrWlnUK80QDLeutYJxvsAxp' +
    'hYwhh1n5mVu_GooJOy3M9SiqnWcs8J3sPw-kTDMJBKH68Hd-fv4B_RZ7pcHK' +
    'Ogvb", "y": "AYPWkRAZ-7LQGExuu3nXxkpfVdKYb5RUmXHuRNUgSWmPNGu' +
    'V_Odqjp5SoXf6-ARpZHgmyiGQZfN6TVZN3snGJwOf"}';
  KEY_ED =
    '-----BEGIN PRIVATE KEY-----'#10 +
    'MC4CAQAwBQYDK2VwBCIEIPioqu1GMADMw/TdKHEsHIhBiOTJXIDjrQg9p0NC' +
    'ya8Q'#10 +
    '-----END PRIVATE KEY-----'#10 +
    '';
  PUB_ED =
    '-----BEGIN PUBLIC KEY-----'#10 +
    'MCowBQYDK2VwAyEAAIJOpVgzky+d+FWHMWT1iYTcfp15tOE0aYq52elm/d0='#10 +
    '-----END PUBLIC KEY-----'#10 +
    '';
  JWK_ED =
    '{"x": "AIJOpVgzky-d-FWHMWT1iYTcfp15tOE0aYq52elm_d0", "kty": ' +
    '"OKP", "crv": "Ed25519"}';
  TOKENS: array[0..12, 0..3] of string = (
    ('HS256', SECRET, SECRET,
    'eyJhbGciOiJIUzI1NiIsImtpZCI6ImsxIiwidHlwIjoiSldUIn0.eyJzdWIi' +
    'OiJhbmRyXHUwMGU5IiwibiI6MSwieCI6MS41LCJsaXN0IjpbMSxudWxsLHRy' +
    'dWVdLCJvIjp7ImEiOiJiL2MifSwiZXhwIjoyMDAwMDAwMDAwfQ.4DWkYEYBk' +
    'OIiN7DE58Efg3lPYUrMe79zkrj6JUFa2ro'),
    ('HS384', SECRET, SECRET,
    'eyJhbGciOiJIUzM4NCIsImtpZCI6ImsxIiwidHlwIjoiSldUIn0.eyJzdWIi' +
    'OiJhbmRyXHUwMGU5IiwibiI6MSwieCI6MS41LCJsaXN0IjpbMSxudWxsLHRy' +
    'dWVdLCJvIjp7ImEiOiJiL2MifSwiZXhwIjoyMDAwMDAwMDAwfQ.2R5L4c0DC' +
    'hJvzC_3D4C88fD5ra8o-laeuVty8XoE-DAlZiVQXgf3SU0ZqJsrrE5V'),
    ('HS512', SECRET, SECRET,
    'eyJhbGciOiJIUzUxMiIsImtpZCI6ImsxIiwidHlwIjoiSldUIn0.eyJzdWIi' +
    'OiJhbmRyXHUwMGU5IiwibiI6MSwieCI6MS41LCJsaXN0IjpbMSxudWxsLHRy' +
    'dWVdLCJvIjp7ImEiOiJiL2MifSwiZXhwIjoyMDAwMDAwMDAwfQ.KIKEdT6Ge' +
    'LtK-7OSLXNFsqhV1Xd29nf9vLI0D24p40vksIRnJRDK9UPEIric9CbM-xn_F' +
    '9pdqcl5JcGIrLpgdg'),
    ('RS256', KEY_RSA, PUB_RSA,
    'eyJhbGciOiJSUzI1NiIsImtpZCI6ImsxIiwidHlwIjoiSldUIn0.eyJzdWIi' +
    'OiJhbmRyXHUwMGU5IiwibiI6MSwieCI6MS41LCJsaXN0IjpbMSxudWxsLHRy' +
    'dWVdLCJvIjp7ImEiOiJiL2MifSwiZXhwIjoyMDAwMDAwMDAwfQ.PA-KSrJhf' +
    'ZMC1Q7CrTSig72O_WtIfH_ZHzKWNiyXc-p4i0U0FvgHamRCOCMQroqV_dYsa' +
    'qq4T_wbLIhgSmFn4VOAkFlvX_DG5E6IkcnXZPcG3dUKs3GnHBnpqcwwzDyaf' +
    'XwhQquRSgYuyh3mD1AonDFQ9LEx1TjioPEkRw0VxcJIYWyWwnK2X-mRDs1tR' +
    '1xYbI7a10_O6_KaiBHx3IfTdwik6QDDh08IXN_F2WAayuw6kr6wyT7bAwHTB' +
    'SEop2VkCtMtTWSdbj6wzgXrYtrIrC_phMt7PoHvN72uPTihkEJqZiPj5SNMF' +
    'HqPw7OJ8KfJUhyVEr6oKIJ-7HOeO_NTcg'),
    ('RS384', KEY_RSA, PUB_RSA,
    'eyJhbGciOiJSUzM4NCIsImtpZCI6ImsxIiwidHlwIjoiSldUIn0.eyJzdWIi' +
    'OiJhbmRyXHUwMGU5IiwibiI6MSwieCI6MS41LCJsaXN0IjpbMSxudWxsLHRy' +
    'dWVdLCJvIjp7ImEiOiJiL2MifSwiZXhwIjoyMDAwMDAwMDAwfQ.HY-X3bIQo' +
    '8tHyUGCy3kNtMRGb_N68ykyR-ohZhfMhFPZ4azFNVeK4jhssGi8EBmSkCgnI' +
    'ES-30nnBepqI55ZJyU3tcC16qOmY37IGT7SNJW7xaNpJ5PPoOFvfzzV0Ub6M' +
    'xh_J4J4VBEiT7poh3riE0GPRaInIiqWzHAg--dcsBSYftWptO0KJLosZtICs' +
    'amoa4omsW7pV8ipeaD2x3qGQ5FGijk1dwR2vfZsqgNLfnZB_Brd0Thu-9T38' +
    'MlsHPyxI9NbHJTz5L-cF5SG3KOhVebVTlqfzRDgYRJeIyWL2tKG-eJdNZOkW' +
    'maCo7pqA2AoVgyGOCBuH_QP9AlIL4x89g'),
    ('RS512', KEY_RSA, PUB_RSA,
    'eyJhbGciOiJSUzUxMiIsImtpZCI6ImsxIiwidHlwIjoiSldUIn0.eyJzdWIi' +
    'OiJhbmRyXHUwMGU5IiwibiI6MSwieCI6MS41LCJsaXN0IjpbMSxudWxsLHRy' +
    'dWVdLCJvIjp7ImEiOiJiL2MifSwiZXhwIjoyMDAwMDAwMDAwfQ.lun_cRsbf' +
    'BGG-JYRruRtBMwJIj8GjlTKhhrv6Ss63Ws4R1gVVa2A9sqXIOoRcMSPzlzRL' +
    'FdriFQfJNN12jkU1L8Qgqf3zzoNn--Yxjys_9H36KWzkcA8fn2N2_3nGqMwC' +
    'loXFqkr52sY64kUgO5VcSWpRlXzl2g4kV2-cgtO_hytXesYcdaZAvfjc_ZX0' +
    'bJmHlJN8PPQqGJD1cb8igs9Nq1aVQ1m7OQ_LiWM1Ahaq0UZYW0AxB5TLAN9F' +
    'QbPGZW-rn7pKJdVakMKWluDmRy-tE0E_CeRg34QhF9jG006qV4-jB4blPeWd' +
    'E9aqrWrsb5QOWrA9ysFZONMchyEaqwoig'),
    ('PS256', KEY_RSA, PUB_RSA,
    'eyJhbGciOiJQUzI1NiIsImtpZCI6ImsxIiwidHlwIjoiSldUIn0.eyJzdWIi' +
    'OiJhbmRyXHUwMGU5IiwibiI6MSwieCI6MS41LCJsaXN0IjpbMSxudWxsLHRy' +
    'dWVdLCJvIjp7ImEiOiJiL2MifSwiZXhwIjoyMDAwMDAwMDAwfQ.a0SOZJZln' +
    'DRAZQrpZmQuAH5qGh_E2g00W0_9GRUaEXcAMEIB_R3dRNfiw-39peaNuR5Tl' +
    'yfo2x2MuvDeQkvE7ghzwC8Fb6nslm6ThOQ3p3Z3B61zgzRKWeeCEuKEeS0oW' +
    'LVpdIaXtEGNYolpISlYkPHk8mU4E0iLDlSL1DatqzrlcA_Vmkh4xQ3VkgZsv' +
    'Qz2kFn0gzkoSZfn-YKtwXCsfgqb-pifkmNNrs-NRaDUdpW4Q7RoHCoZVDKsR' +
    'PDlPT98x2-FY9VjddmZjowf6UMSYc3hcgw8MY4Il2ircrNk0t2RnkS5HS1VH' +
    'NmDhieUZcVCg5op-cMww9IYSicxzthTyg'),
    ('PS384', KEY_RSA, PUB_RSA,
    'eyJhbGciOiJQUzM4NCIsImtpZCI6ImsxIiwidHlwIjoiSldUIn0.eyJzdWIi' +
    'OiJhbmRyXHUwMGU5IiwibiI6MSwieCI6MS41LCJsaXN0IjpbMSxudWxsLHRy' +
    'dWVdLCJvIjp7ImEiOiJiL2MifSwiZXhwIjoyMDAwMDAwMDAwfQ.RR1GoCe7H' +
    'xgXlHb2uyHK9EzBmRc7szoRrfi0jFqvGb29baSme1gldA9TwOZSlIpcIpYf0' +
    'KvEiUvVBlAllju3cW64R01i6OBjanDvLRBywwYhj_K7_VOOrYCptTZLOCqcG' +
    'd_mXxpngjKPlCPR7JagHzoQVYGoR7BayA090gfjmCUr1Pxpil2i2gpMXjI1k' +
    '7m86EmfgVmq6iESE3jAWxVeBe60vOAEamDR1rUKxjxULxeKw5UCkcz0g_Fad' +
    '1R47Lzf9lIL9Z-tTBBQYc0Wq3_51tHRFuBodwwBW9ULnBuCksQLEC4sD150K' +
    'qHHAqCsHCBRraLnCfOEtHIvz8qSOwr2fw'),
    ('PS512', KEY_RSA, PUB_RSA,
    'eyJhbGciOiJQUzUxMiIsImtpZCI6ImsxIiwidHlwIjoiSldUIn0.eyJzdWIi' +
    'OiJhbmRyXHUwMGU5IiwibiI6MSwieCI6MS41LCJsaXN0IjpbMSxudWxsLHRy' +
    'dWVdLCJvIjp7ImEiOiJiL2MifSwiZXhwIjoyMDAwMDAwMDAwfQ.P-h7vxDrf' +
    'hM9PI5k9xztWmTYO4gJyOZBrt6BHqq9lG2Ki6igkBrxhNWoUTVCjP_Oya5mP' +
    '6nzhSlqTlqq83VvDnq42EfP3GP4m4InfwhDSVjwBsnrxXtMNlzdP44PBtjA0' +
    'hEfWxPPnnrXfCzz3HNzjztX9xrCXaLcEUJ2cjGakPxai92dcxVbpkMcO1KL2' +
    '9nJFqPPxMSYHxBcHRH0LT9Pf9VtgLBkxT4bxZUVFFB8qa0WLDq4pDuUDgVDD' +
    'exU-SjHhKPWIJcHDLFQ0SfFjxda3xFWLGbgxX2qrwNFpvoEUhAnuGYOIE0tu' +
    'FCnNkv9fNJoK4RVmdxbcsBNcm027Ico8A'),
    ('ES256', KEY_P256, PUB_P256,
    'eyJhbGciOiJFUzI1NiIsImtpZCI6ImsxIiwidHlwIjoiSldUIn0.eyJzdWIi' +
    'OiJhbmRyXHUwMGU5IiwibiI6MSwieCI6MS41LCJsaXN0IjpbMSxudWxsLHRy' +
    'dWVdLCJvIjp7ImEiOiJiL2MifSwiZXhwIjoyMDAwMDAwMDAwfQ.voaiJzBH9' +
    'QCIi_q_rzfNZtII-ZWt1E8Lq-G3kWE34HiE3g0TqqXEky6F2z3Ab1piy8zfA' +
    'EWJC4tsiQ2LkMcBFA'),
    ('ES384', KEY_P384, PUB_P384,
    'eyJhbGciOiJFUzM4NCIsImtpZCI6ImsxIiwidHlwIjoiSldUIn0.eyJzdWIi' +
    'OiJhbmRyXHUwMGU5IiwibiI6MSwieCI6MS41LCJsaXN0IjpbMSxudWxsLHRy' +
    'dWVdLCJvIjp7ImEiOiJiL2MifSwiZXhwIjoyMDAwMDAwMDAwfQ.-bxfLupSU' +
    'GNno-MTmOBtrqDNqOcLTvIpmMNMXpqvyh5IdzNDqW6MFWhlzWBG7UIg9pCy7' +
    '7pGAO_p_QenUkSzCJ-5-FFquK3riyyYjffDlMSC9MyWN7l75hR4-LoUYrkj'),
    ('ES512', KEY_P521, PUB_P521,
    'eyJhbGciOiJFUzUxMiIsImtpZCI6ImsxIiwidHlwIjoiSldUIn0.eyJzdWIi' +
    'OiJhbmRyXHUwMGU5IiwibiI6MSwieCI6MS41LCJsaXN0IjpbMSxudWxsLHRy' +
    'dWVdLCJvIjp7ImEiOiJiL2MifSwiZXhwIjoyMDAwMDAwMDAwfQ.AaITyzQPD' +
    '42w3UgzECWeLc-yB9zWU8MZZbQUSNZIIKdOBxMonhTJmP6485jywHKgXD7Em' +
    'gIk6H7lD-lJB5p60HM9AbX4j-NvskH1U8ANX1awmrfRWmu3hAC7jc-BDSOIG' +
    'TCrAfH383GHyp4-hDuWpfmuoVFfSMZlfeuFIoalPosNUprN'),
    ('EdDSA', KEY_ED, PUB_ED,
    'eyJhbGciOiJFZERTQSIsImtpZCI6ImsxIiwidHlwIjoiSldUIn0.eyJzdWIi' +
    'OiJhbmRyXHUwMGU5IiwibiI6MSwieCI6MS41LCJsaXN0IjpbMSxudWxsLHRy' +
    'dWVdLCJvIjp7ImEiOiJiL2MifSwiZXhwIjoyMDAwMDAwMDAwfQ.Du9JiavRy' +
    'gOjdik6ADLwI2F4HA9v43Pqx_BU5IXcZ4a8GTkcM5cj1dm0TB6nMC2GyieDe' +
    'VBlN2qKFWGf5CMODQ'));
