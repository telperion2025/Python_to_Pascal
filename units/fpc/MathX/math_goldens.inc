{ Recorded from CPython 3.12.13 by src/math_goldens.py. }
const
  Goldens: array[0..10297] of string = (
    'sin|f0000000000000000|f0000000000000000',
    'sin|f8000000000000000|f8000000000000000',
    'sin|f7ff0000000000000|!ValueError:math domain error',
    'sin|ffff0000000000000|!ValueError:math domain error',
    'sin|nan|nan',
    'sin|f3ff0000000000000|f3feaed548f090cee',
    'sin|fbff0000000000000|fbfeaed548f090cee',
    'sin|f3fe0000000000000|f3fdeaee8744b05f0',
    'sin|fbfe0000000000000|fbfdeaee8744b05f0',
    'sin|f4000000000000000|f3fed18f6ead1b446',
    'sin|fc000000000000000|fbfed18f6ead1b446',
    'sin|f3ff8000000000000|f3fefeb7a9b2c6d8b',
    'sin|fbff8000000000000|fbfefeb7a9b2c6d8b',
    'sin|f4008000000000000|f3fc210386db6d55b',
    'sin|fc008000000000000|fbfc210386db6d55b',
    'sin|f4024000000000000|fbfe1689ef5f34f52',
    'sin|f4059000000000000|fbfe03425b78c4db8',
    'sin|f408f400000000000|f3fea75cc150a206b',
    'sin|f0000000000000001|f0000000000000001',
    'sin|f8000000000000001|f8000000000000001',
    'sin|f0010000000000000|f0010000000000000',
    'sin|f8010000000000000|f8010000000000000',
    'sin|f7fefffffffffffff|f3f7452fc98b34e97',
    'sin|fffefffffffffffff|fbf7452fc98b34e97',
    'sin|f3bc79ca10c924223|f3bc79ca10c924223',
    'sin|fbbc79ca10c924223|fbbc79ca10c924223',
    'sin|f3e45798ee2308c3a|f3e45798ee2308c3a',
    'sin|f4480f0cf064dd592|fbfeb453ab76bf397',
    'sin|fc480f0cf064dd592|f3feb453ab76bf397',
    'sin|f7e37e43c8800759c|fbfea2c16b010e385',
    'sin|f400921fb54442d18|f3ca1a62633145c07',
    'sin|f3ff921fb54442d18|f3ff0000000000000',
    'sin|f3fe921fb54442d18|f3fe6a09e667f3bcc',
    'sin|f401921fb54442d18|fbcb1a62633145c07',
    'sin|f402921fb54442d18|fbcc1a62633145c07',
    'sin|fc00921fb54442d18|fbca1a62633145c07',
    'sin|f4005bf0a8b145769|f3fda4a3d9c2131df',
    'sin|f40862e42fefa39ef|fbfcb963d50b6322a',
    'sin|f40862e42fefa39f0|fbfcb963d50b6228a',
    'sin|f408633ce8fb9f87d|f3fdd527095c37c70',
    'sin|f408633ce8fb9f87e|f3fdd527095c3838d',
    'sin|fc087490a3d70a3d7|f3fe1562d526ee737',
    'sin|fc08749999999999a|f3fe32ce7fdda9257',
    'sin|f408fffffcb923a2a|fbfc44e0ea02dd2c1',
    'sin|f4090000000000000|fbfc44ad2614e80ab',
    'sin|fc090c80000000000|f3fda5ecc9be3239d',
    'sin|fc090cb999999999a|fbfdd4995e524d073',
    'sin|fc090cc0000000000|fbfe1693e166aaf59',
    'sin|fc090cc6666666666|fbfe40128313c1fc9',
    'sin|f3fefffffffffffff|f3feaed548f090ced',
    'sin|f3ff0000000000001|f3feaed548f090cef',
    'sin|fbfefffffffffffff|fbfeaed548f090ced',
    'sin|f3feb000000000000|f3fe7e893f5037959',
    'sin|f3fd0000000000000|f3fcfaaeed4f31577',
    'sin|f3ff4000000000000|f3fee5e14fe11418c',
    'sin|f4006db6db6db6db7|f3fd1f5d5034d753e',
    'sin|f4018000000000000|fbfd1e1f18ab0a2c0',
    'sin|f403c000000000000|f3fd156853b4514d6',
    'sin|f403a800000000000|f3fef56e5d70701c0',
    'sin|f403b333333333333|f3fec23014281659a',
    'sin|f4037000000000000|fbfeb143cd0247d02',
    'sin|f4038000000000000|fbfecfa7f7919140f',
    'sin|f4065600000000000|f3fef403b7dec79d0',
    'sin|f406573fae561f647|f3fed60f15585198e',
    'sin|f406573fae561f651|f3fed60f155851598',
    'sin|f4065800000000000|f3fe6ad55eee30699',
    'sin|f4069000000000000|fbfebf20d2c67047f',
    'sin|f4069100000000000|fbfe10cdd16148431',
    'sin|fc069100000000000|f3fe10cdd16148431',
    'sin|fc069300000000000|fbfdb25f8f487e020',
    'sin|fc065500000000000|fbfe8200c6303d913',
    'sin|fc066880000000000|f3fed93eea540d740',
    'sin|f0003986b3c0cf469|f0003986b3c0cf469',
    'sin|f00045080ae75f218|f00045080ae75f218',
    'sin|f8003986b3c0cf469|f8003986b3c0cf469',
    'sin|f4340000000000000|fbfeb2a66c8f35586',
    'sin|fc3e0000000000000|fbfefff6dfd42dc54',
    'sin|f43e0000000000000|f3fefff6dfd42dc54',
    'sin|f3fe6a0902de00d1b|f3fe4c9c8982e857d',
    'sin|f433fffffffffffff|fbf8c9176a7414f8f',
    'sin|f4330000000000002|fbfe9c50116c55934',
    'sin|fc1e65a0bc0000000|fbfef958b458cc91b',
    'sin|fdbb2363e7651e7c3|fbfe7a9cd58787d51',
    'sin|fb6e5858939a32148|fb6e5858939a32148',
    'sin|f15bd25d52501e667|f15bd25d52501e667',
    'sin|fcce2780fa5cffcd9|fbfefffb9227daa5d',
    'sin|f60a7cacea274c75b|fbf9ee7aaaf896b13',
    'sin|fb028567e06a79447|fb028567e06a79447',
    'sin|f716aaaffdf14266b|f3fe98501ed6b6c83',
    'sin|f79e566d3e4430ef8|fbfefdcfdb8d1776d',
    'sin|fd75f7a29d3488375|f3fd5acb590479185',
    'sin|fc2f35c025a7ad95c|fbfe6ec8f73117705',
    'sin|f20253db2ed1e7b5c|f20253db2ed1e7b5c',
    'sin|fd466c41788a3ae2d|fbfde7cdc96fc48f6',
    'sin|ff7540219dd617638|fbfe650bf8cd0d4bd',
    'sin|f1556a26c3b090647|f1556a26c3b090647',
    'sin|fad010e14d1ff0977|fad010e14d1ff0977',
    'sin|fbf96f2f18289f4ac|fbf96f2739d60ecae',
    'sin|f243c35093fc2b842|f243c35093fc2b842',
    'sin|f412ed6ee8728bd37|f3fefb82f7bbddbaa',
    'sin|f5ed56825c124bf71|f3fb6ff3da6c72f4b',
    'sin|fb1f4f07acdc234dc|fb1f4f07acdc234dc',
    'sin|fef7111156012336e|fbfec46da439f027f',
    'sin|fbc84e4926e488b42|fbc84e4926e488b42',
    'sin|f1f4407d0a28d263a|f1f4407d0a28d263a',
    'sin|f4c52599bae9bc7ed|f3fedc9a52f73e51c',
    'sin|f4f742abdcd930272|fbfebcb69548de16a',
    'sin|fc03cdc01fb353059|f3fe1ac1ac9091d44',
    'sin|f40344e7f10fb99cc|f3fefcb14c69f9a9c',
    'sin|fc03fcf5f7721271c|fbfd893723c23e5e9',
    'sin|f4036f9996fe67768|fbfeaa4f27d7d62bf',
    'sin|f404231cbfe95c3d4|fbfeeeb24ac6d9260',
    'sin|f403137f116f672a4|fbfeff12461f8b57c',
    'sin|f403777fb0aeb4488|fbfefdc64a27b25c3',
    'sin|fc035965e7a555fad|fbfd925117a176ed3',
    'sin|fc035d37bef2b5006|fbfc50778f712d794',
    'sin|fc01223cde1c14908|f3fef7f661e07fe9c',
    'sin|f403c4f2e648a2574|fbfa1e65c61d7b350',
    'sin|fc041abdd65bbc86a|f3fe69f532b5d2b46',
    'sin|fc02286cad0bbe3fe|fbfc49570cc893384',
    'sin|f404081a2cebb1e42|f3feffd3807a2357f',
    'sin|fc041ed48fb3d163c|f3feecd3dbef16dc2',
    'sin|f400077088e92b750|f3fec465b324b1e35',
    'sin|fc0393467ddb6f71c|fbfb268776780baab',
    'sin|fc01b1d8802612f40|fbfde7057f4feef00',
    'sin|fc03202b403564d3b|f3fe7cea08c9257c4',
    'sin|f4036f95d4e798054|fbfeaa0c81a73b00f',
    'sin|fc04141e87c7f9e50|fbfa5cf8513bf666c',
    'sin|fc02f5148691124e4|fbfa92f2600f7d948',
    'sin|fc043cb0efb7233a0|fbfee692476fb0766',
    'sin|fc03ce0ed2675df1c|f3fe22e7a77338686',
    'sin|fc0287721b1a14f3e|f3fd4f64e343fecd2',
    'sin|f4111cbe6e41d1c18|f3fcc9b997dcff761',
    'sin|f411c5faacca870e8|f3fe3d5bb0afa888a',
    'sin|fc12748c92f59a972|fbfe7b4a0bffbe565',
    'sin|fc0f704073790de70|f3fdc7c79d23fea8f',
    'sin|fc121176695733540|f3fdab4dfb5290ed8',
    'sin|fc11779fbf9ad196c|fbfee40dd1aa58256',
    'sin|fc117655f47e5115c|fbfeffa81dce79852',
    'sin|fc11ae6e409c5bcf2|fbfeed16dd26c4022',
    'sin|fc0e5f6744f4cf450|f3fefc6e696ad9995',
    'sin|f4124c3c124a1763c|fbfeb1899e853ccd9',
    'sin|f412722f0072db134|f3fe1d913b26d19ff',
    'sin|f411987494e90900c|fbfe5e0c69dde66c8',
    'sin|fc12a0791d5e8d04e|fbfe6daff031a085d',
    'sin|f4122556912938082|f3fe70079f1b39411',
    'sin|fc0fad21babedfa18|fbfe2b2a8e4e55c3e',
    'sin|f40f4e052e845d5d0|f3feef0ffef2a7b66',
    'sin|f412c1d5fe266c4e2|fbfef025b4850f6c5',
    'sin|f4123d1cfc6bd6074|fbfead5f6db6ae191',
    'sin|f4122ab4b8e347a50|f3f7b5db0fd984945',
    'sin|fc1184ea929325a7a|f3f8d5027a48d0bfa',
    'sin|f4129d67b7783462e|f3fe6e06040ec26b6',
    'sin|f410277377ea99418|fbfbbd83cb2be02cc',
    'sin|f41267addeaa280f8|f3fed5e52e7869a59',
    'sin|f40fe8e6009389290|fbfb7a70f8dee1cd7',
    'sin|fc120445c06bd0b94|f3fe7f4ff4ab8a7ad',
    'sin|fbd20c1a89544c135|fbd20c1a89544c135',
    'sin|fbe62dfdc0e7ae865|fbe62dfdc0e7ae864',
    'sin|fbbb2319030e28859|fbbb2319030e28859',
    'sin|fbf7a402b8c2cdd1c|fbf7a401fc54dd701',
    'sin|fbc96d02ac7b1ce67|fbc96d02ac7b1ce67',
    'sin|fbcb58480cb005000|fbcb58480cb005000',
    'sin|f3d03290d795e68b7|f3d03290d795e68b7',
    'sin|f3d372e1a07044474|f3d372e1a07044474',
    'sin|f3a791861170cf8db|f3a791861170cf8db',
    'sin|fbb8e83f87ef9bc06|fbb8e83f87ef9bc06',
    'sin|fbbc1a5819815be21|fbbc1a5819815be21',
    'sin|fbd675d699a5faf1c|fbd675d699a5faf1c',
    'sin|fbbf34d67d2e83a2b|fbbf34d67d2e83a2b',
    'sin|fbb92358fbe08c884|fbb92358fbe08c884',
    'sin|fbd590872cf629b84|fbd590872cf629b84',
    'sin|fbd1ad708bc9c8776|fbd1ad708bc9c8776',
    'sin|f3c2b704fcff4d455|f3c2b704fcff4d455',
    'sin|fbf13aa47c5fb4bdb|fbf13aa47c5ac142e',
    'sin|fbd480cfba8ebcc00|fbd480cfba8ebcc00',
    'sin|f3c91685beac0b02c|f3c91685beac0b02c',
    'sin|f3d6cfec71cef918c|f3d6cfec71cef918c',
    'sin|f3e09aaf680ee8b79|f3e09aaf680ee8b79',
    'sin|f3f18cfbfd2f2916a|f3f18cfbfd253760e',
    'sin|fbc2d57123fd5f383|fbc2d57123fd5f383',
    'sin|fbcf823b7a8e78b36|fbcf823b7a8e78b36',
    'cos|f0000000000000000|f3ff0000000000000',
    'cos|f8000000000000000|f3ff0000000000000',
    'cos|f7ff0000000000000|!ValueError:math domain error',
    'cos|ffff0000000000000|!ValueError:math domain error',
    'cos|nan|nan',
    'cos|f3ff0000000000000|f3fe14a280fb5068c',
    'cos|fbff0000000000000|f3fe14a280fb5068c',
    'cos|f3fe0000000000000|f3fec1528065b7d50',
    'cos|fbfe0000000000000|f3fec1528065b7d50',
    'cos|f4000000000000000|fbfdaa22657537205',
    'cos|fc000000000000000|fbfdaa22657537205',
    'cos|f3ff8000000000000|f3fb21bd54fc5f9a7',
    'cos|fbff8000000000000|f3fb21bd54fc5f9a7',
    'cos|f4008000000000000|fbfefae04be85e5d2',
    'cos|fc008000000000000|fbfefae04be85e5d2',
    'cos|f4024000000000000|fbfead9ac890c6b1f',
    'cos|f4059000000000000|f3feb981dbf665fdf',
    'cos|f408f400000000000|f3fe1ff026793f1bb',
    'cos|f0000000000000001|f3ff0000000000000',
    'cos|f8000000000000001|f3ff0000000000000',
    'cos|f0010000000000000|f3ff0000000000000',
    'cos|f8010000000000000|f3ff0000000000000',
    'cos|f7fefffffffffffff|fbfefffe62ecfab75',
    'cos|fffefffffffffffff|fbfefffe62ecfab75',
    'cos|f3bc79ca10c924223|f3ff0000000000000',
    'cos|fbbc79ca10c924223|f3ff0000000000000',
    'cos|f3e45798ee2308c3a|f3ff0000000000000',
    'cos|f4480f0cf064dd592|f3fe0be2cef01c8f4',
    'cos|fc480f0cf064dd592|f3fe0be2cef01c8f4',
    'cos|f7e37e43c8800759c|fbfe2699022adc4c1',
    'cos|f400921fb54442d18|fbff0000000000000',
    'cos|f3ff921fb54442d18|f3c91a62633145c07',
    'cos|f3fe921fb54442d18|f3fe6a09e667f3bcd',
    'cos|f401921fb54442d18|f3ff0000000000000',
    'cos|f402921fb54442d18|f3ff0000000000000',
    'cos|fc00921fb54442d18|fbff0000000000000',
    'cos|f4005bf0a8b145769|fbfed2cec9a554007',
    'cos|f40862e42fefa39ef|f3fef3f7a97bc6780',
    'cos|f40862e42fefa39f0|f3fef3f7a97bc685d',
    'cos|f408633ce8fb9f87d|f3fec71a27e199ac4',
    'cos|f408633ce8fb9f87e|f3fec71a27e1998ef',
    'cos|fc087490a3d70a3d7|fbfeae598e100200d',
    'cos|fc08749999999999a|fbfe99e50cc5da93e',
    'cos|f408fffffcb923a2a|f3fef98455ba23e81',
    'cos|f4090000000000000|f3fef98669d7aedb8',
    'cos|fc090c80000000000|f3fed2848cd5d0d73',
    'cos|fc090cb999999999a|f3fec73ea39548b68',
    'cos|fc090cc0000000000|f3fead9455a80cf02',
    'cos|fc090cc6666666666|f3fe8f9f391528768',
    'cos|f3fefffffffffffff|f3fe14a280fb5068c',
    'cos|f3ff0000000000001|f3fe14a280fb5068a',
    'cos|fbfefffffffffffff|f3fe14a280fb5068c',
    'cos|f3feb000000000000|f3fe544f10f592ca5',
    'cos|f3fd0000000000000|f3fef01549f7deea1',
    'cos|f3ff4000000000000|f3fd42e3dd88bd952',
    'cos|f4006db6db6db6db7|fbfeeb6d0774d6bbe',
    'cos|f4018000000000000|f3feeb9b7097822f5',
    'cos|f403c000000000000|fbfeecdaad1582500',
    'cos|f403a800000000000|f3fc9df9049b7cdd9',
    'cos|f403b333333333333|fbfde7bfeb1e4fea2',
    'cos|f4037000000000000|fbfe10cf7d591f272',
    'cos|f4038000000000000|f3fdb25bfb50a609a',
    'cos|f4065600000000000|f3fcb8891c743ed8b',
    'cos|f406573fae561f647|fbfd95e6494171ec9',
    'cos|f406573fae561f651|fbfd95e6494173126',
    'cos|f4065800000000000|fbfe693dfb46c14c5',
    'cos|f4069000000000000|f3fdf2e1536cad6e8',
    'cos|f4069100000000000|f3feb144da7ad1ca8',
    'cos|fc069100000000000|f3feb144da7ad1ca8',
    'cos|fc069300000000000|f3fecfa7210aa59b8',
    'cos|fc065500000000000|f3fe505f0edf31ac0',
    'cos|fc066880000000000|fbfd86ce7cb251982',
    'cos|f0003986b3c0cf469|f3ff0000000000000',
    'cos|f00045080ae75f218|f3ff0000000000000',
    'cos|f8003986b3c0cf469|f3ff0000000000000',
    'cos|f4340000000000000|fbfe0e9918bb35aac',
    'cos|fc3e0000000000000|f3f882aa375b3c33e',
    'cos|f43e0000000000000|f3f882aa375b3c33e',
    'cos|f3fe6a0902de00d1b|f3fe853f5b73f82b6',
    'cos|f433fffffffffffff|fbfefff33f44e67c2',
    'cos|f4330000000000002|fbfe2f8c9f86fc08a',
    'cos|fc1e65a0bc0000000|fbfc4917f746fa4f0',
    'cos|f2802dbbcb000c86a|f3ff0000000000000',
    'cos|fb910eb7ff92b3d46|f3ff0000000000000',
    'cos|fb840e0881bf1a710|f3ff0000000000000',
    'cos|f125b76876f106c58|f3ff0000000000000',
    'cos|f8a34c7639b93a0e2|f3ff0000000000000',
    'cos|f8b96e1ce20cca392|f3ff0000000000000',
    'cos|f5bf8d6f4f826c14a|f3fb9ee73eff7f806',
    'cos|f9a10b96fd0daf263|f3ff0000000000000',
    'cos|f2c74665df06944ce|f3ff0000000000000',
    'cos|fc2216a9f1be29bc6|f3fefef6b29af38eb',
    'cos|f4e9959f6d225751f|f3febc4f03542e612',
    'cos|fc756f6f441bded1c|fbfc93357fb0490d8',
    'cos|f0be2d7557eb51d73|f3ff0000000000000',
    'cos|fa815314a1d99b52c|f3ff0000000000000',
    'cos|f48765f72f58f9e18|f3fce917a010e1c02',
    'cos|fe6e7e2033e2a3b56|f3fe2c07be639b00f',
    'cos|f800000013f12bba8|f3ff0000000000000',
    'cos|fef258255bf355a31|f3fe52020b379f713',
    'cos|f398339f5c9211b52|f3ff0000000000000',
    'cos|f7870c9838b1ac2f0|f3fef8e9a6574893b',
    'cos|f925b9ee787de0dd3|f3ff0000000000000',
    'cos|f84b485f60f70e5eb|f3ff0000000000000',
    'cos|fb6f34ceeafe788a0|f3ff0000000000000',
    'cos|f57a7bd1a1fc53f0e|fbfec88079dda29e5',
    'cos|faff483763567c89e|f3ff0000000000000',
    'cos|fc03875536974c1e6|f3fe8fe6e6b3e30e6',
    'cos|f403555463530b484|fbfe9516b065fcadd',
    'cos|fc03b28d6cab94af3|fbfdc2eb7325a5841',
    'cos|f403a236df54bf748|f3fe1231a0a5a5530',
    'cos|fc0384c2a3e23ef93|f3fe578f0ff16e94c',
    'cos|f40224128fc031034|fbfee981d79739004',
    'cos|f40219be01a8e6dc8|fbfea09b3fbf94a89',
    'cos|f401d69e73d041dc0|f3fdeb6f72206ded3',
    'cos|f40022822c4073f20|fbfe495eaa1977bc2',
    'cos|f4043773104f42f10|f3fd544266388ab44',
    'cos|f402c2345c4d51af4|f3fb17703412d879c',
    'cos|f40191941d4f93d80|f3fefffb3e1c044cc',
    'cos|f401553f52169c9a0|f3fe2952d98bbfcfe',
    'cos|f403376da02dff462|f3fea24631af37a06',
    'cos|fc042ea87c3f7abd3|f3fefb77b8c0646f3',
    'cos|f4038cd939c4a2194|f3fee46c132fd3da7',
    'cos|fc039d82421c7b46a|f3fe83c298a6b79a9',
    'cos|fc030c74ac5c65ea2|fbfdeb2dc440372e9',
    'cos|f400251d6f96ba650|fbfe51488161321bc',
    'cos|fc040dd6c4ec8315e|fbfe5a6c3badd1949',
    'cos|f403a49ec6da6b9e0|f3fd9ca7879c13c71',
    'cos|f4040e3ccc5b11cea|fbfe6cc46fffa90c2',
    'cos|fc0439b646425503b|f3fac9c05ac1f9c95',
    'cos|fc02ed2edfdf71ae4|fbfee9bc2214f5341',
    'cos|f403f810d872b5440|f3fefe02ab92ccb04',
    'cos|fc128a9e09d7b5f26|fbf9b493306d63844',
    'cos|f411512378c9d62c4|f3feed5dd0570fe7c',
    'cos|fc12dc3b3a88d1027|fbfd000bf309307c2',
    'cos|f41232c388ac1297e|fbfeeb29f84145fc2',
    'cos|f4120fabea8544a4c|f3fe1a5e87c13b727',
    'cos|f412a4e767a411474|fbfe2c0a4fa5e40fc',
    'cos|f411ec3b3933ebedc|f3fb5de6ea7a5c768',
    'cos|fc1164e3065217230|fbfeff5b3c0f1d5d9',
    'cos|f412728084d9f7c6c|f3fe803e67c23c612',
    'cos|fc1197a3cd6848494|f3fef52233364397e',
    'cos|f412593030bc2a428|f3fe68d8fd5a6a28a',
    'cos|fc12bcda2437baeec|f3f99f4642cd93798',
    'cos|fc1264a7f8fef5636|f3fde5291359448aa',
    'cos|f412946a7085d4864|f3fee73ac7876404d',
    'cos|fc12ca2bbc18adc3c|fbfef9aca6389cc26',
    'cos|fc12978c1131f37e0|fbfccf08452957e41',
    'cos|f40eef28ffadc0ca0|fbfdb2a9bc66bbd20',
    'cos|f412145cdbd34278e|f3fa1440726d2804e',
    'cos|f41081ee5d7f04f90|fbfeffde3fccafd1b',
    'cos|fc10986b10db597c8|f3feb232be86ede7b',
    'cos|fc11717558588d7b6|fbfe384078a2569df',
    'cos|fc1231703d93096d8|fbfee994b5b98e60c',
    'cos|fc12519b057d9168c|fbfd453bdca54e1e2',
    'cos|f411a6492fc49007c|f3fe9cda2a9b9c325',
    'cos|f40e665fe84d134e0|fbf8762600cd924b5',
    'cos|fbd42a3c76eb14c67|f3ff0000000000000',
    'cos|f3eb0212ae73f9356|f3fefffffffffefbd',
    'cos|f3a18d09b14c7a7d4|f3ff0000000000000',
    'cos|f3ab496f2b47db3a4|f3ff0000000000000',
    'cos|f39d26ef7ec6c71c1|f3ff0000000000000',
    'cos|f3c925128653dd9b8|f3ff0000000000000',
    'cos|f3cc22279ce333cff|f3ff0000000000000',
    'cos|f3ed31bb5f54e401a|f3feffffffffe92e0',
    'cos|f3cfaea679ffa0f2a|f3ff0000000000000',
    'cos|f3ae0f2d4a50cc5d4|f3ff0000000000000',
    'cos|f3d3862a106a6f78f|f3ff0000000000000',
    'cos|fbfa33d63964ba377|f3feffa377e9698b5',
    'cos|fbb926f56a92e9bbd|f3ff0000000000000',
    'cos|fbcd0b8112a5d0059|f3ff0000000000000',
    'cos|f3e39a196bf7039ff|f3ff0000000000000',
    'cos|fbd24374d3ac55914|f3ff0000000000000',
    'cos|fbd6690ca6978fe2a|f3ff0000000000000',
    'cos|f3be0d5d5971a0530|f3ff0000000000000',
    'cos|fbfa9422c2b9e0faa|f3feff6088d8f57ce',
    'cos|f39e0ba86ece446d5|f3ff0000000000000',
    'cos|fba85130f8a145edb|f3ff0000000000000',
    'cos|f3d01b59cd64f0d69|f3ff0000000000000',
    'cos|f3d32f64e7ab8f0f2|f3ff0000000000000',
    'cos|fbea18f15d4356be5|f3feffffffffffb2f',
    'cos|f3b5077ff553f28b2|f3ff0000000000000',
    'tan|f0000000000000000|f0000000000000000',
    'tan|f8000000000000000|f8000000000000000',
    'tan|f7ff0000000000000|!ValueError:math domain error',
    'tan|ffff0000000000000|!ValueError:math domain error',
    'tan|nan|nan',
    'tan|f3ff0000000000000|f3ff8eb245cbee3a6',
    'tan|fbff0000000000000|fbff8eb245cbee3a6',
    'tan|f3fe0000000000000|f3fe17b4f5bf3474a',
    'tan|fbfe0000000000000|fbfe17b4f5bf3474a',
    'tan|f4000000000000000|fc0017af62e0950f8',
    'tan|fc000000000000000|f40017af62e0950f8',
    'tan|f3ff8000000000000|f402c33ed50b88777',
    'tan|fbff8000000000000|fc02c33ed50b88777',
    'tan|f4008000000000000|fbfc23ef71254b86f',
    'tan|fc008000000000000|f3fc23ef71254b86f',
    'tan|f4024000000000000|f3fe4bf5f34be3782',
    'tan|f4059000000000000|fbfe2ca74d62b5d38',
    'tan|f408f400000000000|f3ff786729f34311a',
    'tan|f0000000000000001|f0000000000000001',
    'tan|f8000000000000001|f8000000000000001',
    'tan|f0010000000000000|f0010000000000000',
    'tan|f8010000000000000|f8010000000000000',
    'tan|f7fefffffffffffff|fbf74530cfe729484',
    'tan|fffefffffffffffff|f3f74530cfe729484',
    'tan|f3bc79ca10c924223|f3bc79ca10c924223',
    'tan|fbbc79ca10c924223|fbbc79ca10c924223',
    'tan|f3e45798ee2308c3a|f3e45798ee2308c3a',
    'tan|f4480f0cf064dd592|fbffa0f79c1b6b257',
    'tan|fc480f0cf064dd592|f3ffa0f79c1b6b257',
    'tan|f7e37e43c8800759c|f3ff6be411f37ac77',
    'tan|f400921fb54442d18|fbca1a62633145c07',
    'tan|f3ff921fb54442d18|f434d02967c31cdb5',
    'tan|f3fe921fb54442d18|f3fefffffffffffff',
    'tan|f401921fb54442d18|fbcb1a62633145c07',
    'tan|f402921fb54442d18|fbcc1a62633145c07',
    'tan|fc00921fb54442d18|f3ca1a62633145c07',
    'tan|f4005bf0a8b145769|fbfdcd5cdb683b402',
    'tan|f40862e42fefa39ef|fbfcc403451851ab4',
    'tan|f40862e42fefa39f0|fbfcc4034518509ec',
    'tan|f408633ce8fb9f87d|f3fe07e74901b08c9',
    'tan|f408633ce8fb9f87e|f3fe07e74901b0dd9',
    'tan|fc087490a3d70a3d7|fbfe4a03b3b99099d',
    'tan|fc08749999999999a|fbfe7f3b880c4bab6',
    'tan|f408fffffcb923a2a|fbfc490b8648312d5',
    'tan|f4090000000000000|fbfc48d5be43ada02',
    'tan|fc090c80000000000|f3fdcf0f47e38cd1f',
    'tan|fc090cb999999999a|fbfe07827898ad003',
    'tan|fc090cc0000000000|fbfe4c06c9915c53d',
    'tan|fc090cc6666666666|fbfe9a1482df21d80',
    'tan|f3fefffffffffffff|f3ff8eb245cbee3a4',
    'tan|f3ff0000000000001|f3ff8eb245cbee3a9',
    'tan|fbfefffffffffffff|fbff8eb245cbee3a4',
    'tan|f3feb000000000000|f3ff1fc40b1b79d0e',
    'tan|f3fd0000000000000|f3fd05785a43c4c56',
    'tan|f3ff4000000000000|f4008139943e231a8',
    'tan|f4006db6db6db6db7|fbfd2b65357e6eb96',
    'tan|f4018000000000000|fbfd29fd86ebb95be',
    'tan|f403c000000000000|fbfd202f150eeb3ec',
    'tan|f403a800000000000|f40136158850b0ca6',
    'tan|f403b333333333333|fbffd892128f213dd',
    'tan|f4037000000000000|f3ff9691335235035',
    'tan|f4038000000000000|fc0011444b8486cc1',
    'tan|f4065600000000000|f401229058a05cb85',
    'tan|f406573fae561f647|fc00287715d1d614a',
    'tan|f406573fae561f651|fc00287715d1d5161',
    'tan|f4065800000000000|fbff0120b3f2a767c',
    'tan|f4069000000000000|fbffcae314c80f948',
    'tan|f4069100000000000|fbfe426053fb03196',
    'tan|fc069100000000000|f3fe426053fb03196',
    'tan|fc069300000000000|fbfddfaad58b2ca2a',
    'tan|fc065500000000000|fbff25c5dbf5d7954',
    'tan|fc066880000000000|fc003600924ae9190',
    'tan|f0003986b3c0cf469|f0003986b3c0cf469',
    'tan|f00045080ae75f218|f00045080ae75f218',
    'tan|f8003986b3c0cf469|f8003986b3c0cf469',
    'tan|f4340000000000000|f3ff9b33af5ae241f',
    'tan|fc3e0000000000000|fc0552f50e757941d',
    'tan|f43e0000000000000|f40552f50e757941d',
    'tan|f3fe6a0902de00d1b|f3feb580da805c696',
    'tan|f433fffffffffffff|f3f8c922cd58ff0e4',
    'tan|f4330000000000002|f3ff5bb9ec9e158c0',
    'tan|fc1e65a0bc0000000|f401891b289d24f04',
    'tan|f91c0f37c087f03d6|f91c0f37c087f03d6',
    'tan|f2352755f99eae0a7|f2352755f99eae0a7',
    'tan|f040386d753901f51|f040386d753901f51',
    'tan|f269121ffda3f3eaa|f269121ffda3f3eaa',
    'tan|fdbe4b5bd5ea4b208|fbfbbcd82e8afc4d0',
    'tan|f23c77fdc0edffda1|f23c77fdc0edffda1',
    'tan|fce713dced010a562|f3fe0bb2c6fd551bc',
    'tan|fff73cdd180610794|f4013dd1b4bcd888b',
    'tan|fabcb7ea4b9100812|fabcb7ea4b9100812',
    'tan|f72f265f709dc2f65|fbfe709212eccc8eb',
    'tan|f5664de9db93c2608|fbfe93510e689ee61',
    'tan|f721ee98a2d41f77a|fc00cf5f8a9ed8c63',
    'tan|f9a8046b5670455d8|f9a8046b5670455d8',
    'tan|fd0e133b34194e001|f3fdf54ec200a5f68',
    'tan|f7cc499749e0d1406|fbfd4a46dae03b422',
    'tan|fbc69c223c391799e|fbc69c223c391799e',
    'tan|f0000000764df2693|f0000000764df2693',
    'tan|faec7afd79ae5bd26|faec7afd79ae5bd26',
    'tan|f338c8e825498fba1|f338c8e825498fba1',
    'tan|f9932d57eb44886c4|f9932d57eb44886c4',
    'tan|fa11315769006fb8c|fa11315769006fb8c',
    'tan|fc24386ed7bd08f50|f3fd95d2cc03ad0ed',
    'tan|feb634ef6a5ac39d6|fbfd8163c87861045',
    'tan|f20a254b149df3cfd|f20a254b149df3cfd',
    'tan|f3c462e0ce5191f54|f3c462e0ce5191f54',
    'tan|fc03660ab9541a9b7|fbfda0b349c673cd4',
    'tan|f40431be0fee5addc|f3fe24435872d7c29',
    'tan|f4036d7f33c433b94|f3ff24d4de0c7029c',
    'tan|f403c7586d4ca59cc|f3fc7ebe152d2a258',
    'tan|f4042ba3d9f84dcbc|fbfcfe1a201f6bd01',
    'tan|f402ad09066404444|f3ff1e2a8f1400fa1',
    'tan|fc03e35f94bb79874|f4004e43ba8737692',
    'tan|f403575aa4d2fed90|fbfe2d08f44255960',
    'tan|fc04269044a629160|f3ff34d5edc4af19c',
    'tan|fc02d7a9e464482ac|f3ff74560be3a355c',
    'tan|fbffb44e257a01220|f401dc7922137afc2',
    'tan|fc030d7964488102c|fc001249ea70c74ed',
    'tan|fc039aac57a3ed21a|fbfe2efa70a20ca62',
    'tan|fc031926ea8b62386|f400a7ea9c2db3fd5',
    'tan|f4037274d1873c2ac|f40027c6b2cc09cb0',
    'tan|fc032b9201b67496e|f3fc0446670a1f017',
    'tan|fc028d471322efd20|f3fc388d2eac56036',
    'tan|fc03822a4aa0f0b66|f3ff8c70891b0b526',
    'tan|fc0267871883e7844|f40105e79b9760859',
    'tan|fc0318039482f522a|f4011b62b896fa8d2',
    'tan|fc0414249b87b36e4|f3fa44eff26fb28aa',
    'tan|fc0423a4913f8ba5e|f4007955ecbd5aa59',
    'tan|fc0386c8d9f4ce85f|f3feb6ed62bd3bb88',
    'tan|f4036aedaf2bc359e|f3fea8315316201f9',
    'tan|f403e450bd5464dd0|fc001b22e2226ec9a',
    'tan|f4129ad8274e707a4|fbfda582bd73a4d41',
    'tan|f41257f0d9a03a876|fc016a6fc2b5a5103',
    'tan|f411af552070921e8|fc01c09070f9101b6',
    'tan|fc120e039e5e590bb|f3fe060c5326ad59c',
    'tan|fc127006818f6dd98|fbff21d0a8df7132d',
    'tan|fc1097c9eab5ae790|fbfec7e6e7db0f37e',
    'tan|f41021d9cebd26a50|f3ffca4aa1947abc2',
    'tan|f41273017b29a6600|f3fe2def0ebcbdac3',
    'tan|fc12af47c44876426|fbfcc5054820f0855',
    'tan|f41291d72e6fac82e|f3ff7eab4f761f9e0',
    'tan|f41250f0313269b92|fc00ba11fdbab4e3e',
    'tan|fc111fd683537abda|f400e4410764a7331',
    'tan|f4106f421e1e9b240|fbfe865700cc0ac8e',
    'tan|fc0cd074744bff880|f3fd512346e9736cd',
    'tan|f40f23a7dc1cd1a70|f3feef49f684b7a0b',
    'tan|fc11b0e212f210d30|f3fc296900455d397',
    'tan|f40dfddf0e3b4e7a0|f3fa501a85fe91e1e',
    'tan|f40d29fe7ac8e0540|fbff854a8521f3570',
    'tan|f40c8231913fa77c0|fbff17ae62ed68b16',
    'tan|f411ee0b29de4c954|f3fe44268ba992473',
    'tan|fc12af62192c91682|fbfd9d8e99959ddf5',
    'tan|f410dcd311ef93a20|f3ff7999eca094720',
    'tan|fc128434422557a0a|f3ff0032ccb2617e1',
    'tan|f40febcf27a7485b0|f3fea49b0387319ef',
    'tan|f410571168fa25b18|f4006cba8018c1c7d',
    'tan|fbbe97942f4220ca5|fbbe97942f4220ca5',
    'tan|fbbf7e91422851808|fbbf7e91422851808',
    'tan|f3bb0eea569d85f35|f3bb0eea569d85f35',
    'tan|f3f15362a6ea034ca|f3f15362a6f6708d3',
    'tan|f3c3ffae7e608b675|f3c3ffae7e608b675',
    'tan|fbab2c58a76b58cf4|fbab2c58a76b58cf4',
    'tan|f3d56d4088779ff14|f3d56d4088779ff14',
    'tan|fbd10945a3959ca1d|fbd10945a3959ca1d',
    'tan|fbd215945ea5238c3|fbd215945ea5238c3',
    'tan|f3c1cb79d935c2922|f3c1cb79d935c2922',
    'tan|fbcc94b380cec2ee1|fbcc94b380cec2ee1',
    'tan|f3a1a226badc96055|f3a1a226badc96055',
    'tan|f3e05fd95230e8a72|f3e05fd95230e8a72',
    'tan|f3bfa60d2e5ad94c9|f3bfa60d2e5ad94c9',
    'tan|f3ac0c50a361eafb8|f3ac0c50a361eafb8',
    'tan|fbb2438127b4bbb8e|fbb2438127b4bbb8e',
    'tan|fbe7596ef71cbf6ce|fbe7596ef71cbf6db',
    'tan|fbf41571a625cef85|fbf41571a7d84da41',
    'tan|fbbbb03d8931413f2|fbbbb03d8931413f2',
    'tan|fba817eef7e3700ad|fba817eef7e3700ad',
    'tan|f3f3b42bba3bf13c7|f3f3b42bbbe1ff36d',
    'tan|f3c56c6710b54976e|f3c56c6710b54976e',
    'tan|fbf1643c71451aecc|fbf1643c715379f2d',
    'tan|f3d288baef80bb299|f3d288baef80bb299',
    'tan|fbab0a3b92b50605b|fbab0a3b92b50605b',
    'asin|f0000000000000000|f0000000000000000',
    'asin|f8000000000000000|f8000000000000000',
    'asin|f7ff0000000000000|!ValueError:math domain error',
    'asin|ffff0000000000000|!ValueError:math domain error',
    'asin|nan|nan',
    'asin|f3ff0000000000000|f3ff921fb54442d18',
    'asin|fbff0000000000000|fbff921fb54442d18',
    'asin|f3fe0000000000000|f3fe0c152382d7366',
    'asin|fbfe0000000000000|fbfe0c152382d7366',
    'asin|f4000000000000000|!ValueError:math domain error',
    'asin|fc000000000000000|!ValueError:math domain error',
    'asin|f3ff8000000000000|!ValueError:math domain error',
    'asin|fbff8000000000000|!ValueError:math domain error',
    'asin|f4008000000000000|!ValueError:math domain error',
    'asin|fc008000000000000|!ValueError:math domain error',
    'asin|f4024000000000000|!ValueError:math domain error',
    'asin|f4059000000000000|!ValueError:math domain error',
    'asin|f408f400000000000|!ValueError:math domain error',
    'asin|f0000000000000001|f0000000000000001',
    'asin|f8000000000000001|f8000000000000001',
    'asin|f0010000000000000|f0010000000000000',
    'asin|f8010000000000000|f8010000000000000',
    'asin|f7fefffffffffffff|!ValueError:math domain error',
    'asin|fffefffffffffffff|!ValueError:math domain error',
    'asin|f3bc79ca10c924223|f3bc79ca10c924223',
    'asin|fbbc79ca10c924223|fbbc79ca10c924223',
    'asin|f3e45798ee2308c3a|f3e45798ee2308c3a',
    'asin|f4480f0cf064dd592|!ValueError:math domain error',
    'asin|fc480f0cf064dd592|!ValueError:math domain error',
    'asin|f7e37e43c8800759c|!ValueError:math domain error',
    'asin|f400921fb54442d18|!ValueError:math domain error',
    'asin|f3ff921fb54442d18|!ValueError:math domain error',
    'asin|f3fe921fb54442d18|f3fece8276c3e139c',
    'asin|f401921fb54442d18|!ValueError:math domain error',
    'asin|f402921fb54442d18|!ValueError:math domain error',
    'asin|fc00921fb54442d18|!ValueError:math domain error',
    'asin|f4005bf0a8b145769|!ValueError:math domain error',
    'asin|f40862e42fefa39ef|!ValueError:math domain error',
    'asin|f40862e42fefa39f0|!ValueError:math domain error',
    'asin|f408633ce8fb9f87d|!ValueError:math domain error',
    'asin|f408633ce8fb9f87e|!ValueError:math domain error',
    'asin|fc087490a3d70a3d7|!ValueError:math domain error',
    'asin|fc08749999999999a|!ValueError:math domain error',
    'asin|f408fffffcb923a2a|!ValueError:math domain error',
    'asin|f4090000000000000|!ValueError:math domain error',
    'asin|fc090c80000000000|!ValueError:math domain error',
    'asin|fc090cb999999999a|!ValueError:math domain error',
    'asin|fc090cc0000000000|!ValueError:math domain error',
    'asin|fc090cc6666666666|!ValueError:math domain error',
    'asin|f3fefffffffffffff|f3ff921fb50442d18',
    'asin|f3ff0000000000001|!ValueError:math domain error',
    'asin|fbfefffffffffffff|fbff921fb50442d18',
    'asin|f3feb000000000000|f3ff0115591d29d12',
    'asin|f3fd0000000000000|f3fd02be9ce0b87cd',
    'asin|f3ff4000000000000|!ValueError:math domain error',
    'asin|f4006db6db6db6db7|!ValueError:math domain error',
    'asin|f4018000000000000|!ValueError:math domain error',
    'asin|f403c000000000000|!ValueError:math domain error',
    'asin|f403a800000000000|!ValueError:math domain error',
    'asin|f403b333333333333|!ValueError:math domain error',
    'asin|f4037000000000000|!ValueError:math domain error',
    'asin|f4038000000000000|!ValueError:math domain error',
    'asin|f4065600000000000|!ValueError:math domain error',
    'asin|f406573fae561f647|!ValueError:math domain error',
    'asin|f406573fae561f651|!ValueError:math domain error',
    'asin|f4065800000000000|!ValueError:math domain error',
    'asin|f4069000000000000|!ValueError:math domain error',
    'asin|f4069100000000000|!ValueError:math domain error',
    'asin|fc069100000000000|!ValueError:math domain error',
    'asin|fc069300000000000|!ValueError:math domain error',
    'asin|fc065500000000000|!ValueError:math domain error',
    'asin|fc066880000000000|!ValueError:math domain error',
    'asin|f0003986b3c0cf469|f0003986b3c0cf469',
    'asin|f00045080ae75f218|f00045080ae75f218',
    'asin|f8003986b3c0cf469|f8003986b3c0cf469',
    'asin|f4340000000000000|!ValueError:math domain error',
    'asin|fc3e0000000000000|!ValueError:math domain error',
    'asin|f43e0000000000000|!ValueError:math domain error',
    'asin|f3fe6a0902de00d1b|f3fe921e737ac9cbd',
    'asin|f433fffffffffffff|!ValueError:math domain error',
    'asin|f4330000000000002|!ValueError:math domain error',
    'asin|fc1e65a0bc0000000|!ValueError:math domain error',
    'asin|fbfe5134b8ca4eef0|fbfe701c08c6e21c9',
    'asin|fbfe20a5927094dde|fbfe32a79d7e83c2e',
    'asin|f3fd3636f11c11c10|f3fd3b2ac02800649',
    'asin|fbfb28378b842d500|fbfb2879ccf48e805',
    'asin|fbfe5e8f7263cdf0a|fbfe8223531f0a9d8',
    'asin|fbfb98dcb81b16f30|fbfb998b52ba3fb77',
    'asin|f3feaa9182a8b93b2|f3fef832f16d5c6a4',
    'asin|fbfddbf141ff5e568|fbfdeefeff4b1a16b',
    'asin|fbfe5df7894b0b400|fbfe81530d16c8e15',
    'asin|fbfb51f9ce9851d80|fbfb525c4a25eaf2c',
    'asin|fbfc68f84f1acd9e0|fbfc6add9478524fa',
    'asin|f3fe16a7490349e24|f3fe26a67c48a0f01',
    'asin|f3fd2de22d90d30f8|f3fd326fd303431f5',
    'asin|fbfe898ac4c7a6b20|fbfec0dfcc25c2dd5',
    'asin|fbfb4d0ecaa676110|fbfb4d6d0767182e7',
    'asin|f3fef6715cc4b9914|f3ff609545b4280a1',
    'asin|f3fe9ae5411ef68de|f3fedcf0c2b8bea5c',
    'asin|f3fcd873eec768b50|f3fcdcbf3b62815ff',
    'asin|fbfd2357371bb1ac8|fbfd276bf4b444413',
    'asin|fbfe074152efb723e|fbfe14801dcdf200c',
    'asin|f3fe414234fa920fa|f3fe5b481e2b94959',
    'asin|f3fe043abaaa239ba|f3fe10fad8f41a7b2',
    'asin|f3fe70d47d19abf6a|f3fe9bd2193cbc721',
    'asin|fbfe458b02634bda0|fbfe60cee480e35b8',
    'asin|fbfe2631ef6c8547c|fbfe396722d78046e',
    'asin|fbe01e7f6a63efac8|fbe01e7f6a63efac8',
    'asin|fbf444a1f4a764937|fbf444a1f60369f2d',
    'asin|f3d97cf80b3ca6795|f3d97cf80b3ca6795',
    'asin|fbadf18dfcc1cd24f|fbadf18dfcc1cd24f',
    'asin|fbe291b355266a51b|fbe291b355266a51b',
    'asin|fbb50200ca006d14c|fbb50200ca006d14c',
    'asin|fb9bd2dca30e3e794|fb9bd2dca30e3e794',
    'asin|fbc80494e54ab4287|fbc80494e54ab4287',
    'asin|fbaa5f85bf6a56d79|fbaa5f85bf6a56d79',
    'asin|f3dca9d866daf9617|f3dca9d866daf9617',
    'asin|fbd89cfd59ab293f9|fbd89cfd59ab293f9',
    'asin|fbb21740c203523ab|fbb21740c203523ab',
    'asin|fbed64dcfdad8b0d9|fbed64dcfdad9246d',
    'asin|f3ca551596c20455b|f3ca551596c20455b',
    'asin|fbbb64ba67219beca|fbbb64ba67219beca',
    'asin|fbdd2347c39949d79|fbdd2347c39949d79',
    'asin|f3fa4fea9265c7ec7|f3fa5002b075122fe',
    'asin|fbdaef2f71cd96eb2|fbdaef2f71cd96eb2',
    'asin|f3d331e79c31f07e2|f3d331e79c31f07e2',
    'asin|f3d23b52e4b8aee72|f3d23b52e4b8aee72',
    'asin|f3e2cd44b81336528|f3e2cd44b81336528',
    'asin|f3cc3fc96bde49632|f3cc3fc96bde49632',
    'asin|f3dc3c3fcb519e26b|f3dc3c3fcb519e26b',
    'asin|fbd6ebcb04923e9e3|fbd6ebcb04923e9e3',
    'asin|fba907a7d187510f9|fba907a7d187510f9',
    'acos|f0000000000000000|f3ff921fb54442d18',
    'acos|f8000000000000000|f3ff921fb54442d18',
    'acos|f7ff0000000000000|!ValueError:math domain error',
    'acos|ffff0000000000000|!ValueError:math domain error',
    'acos|nan|nan',
    'acos|f3ff0000000000000|f0000000000000000',
    'acos|fbff0000000000000|f400921fb54442d18',
    'acos|f3fe0000000000000|f3ff0c152382d7366',
    'acos|fbfe0000000000000|f4000c152382d7366',
    'acos|f4000000000000000|!ValueError:math domain error',
    'acos|fc000000000000000|!ValueError:math domain error',
    'acos|f3ff8000000000000|!ValueError:math domain error',
    'acos|fbff8000000000000|!ValueError:math domain error',
    'acos|f4008000000000000|!ValueError:math domain error',
    'acos|fc008000000000000|!ValueError:math domain error',
    'acos|f4024000000000000|!ValueError:math domain error',
    'acos|f4059000000000000|!ValueError:math domain error',
    'acos|f408f400000000000|!ValueError:math domain error',
    'acos|f0000000000000001|f3ff921fb54442d18',
    'acos|f8000000000000001|f3ff921fb54442d18',
    'acos|f0010000000000000|f3ff921fb54442d18',
    'acos|f8010000000000000|f3ff921fb54442d18',
    'acos|f7fefffffffffffff|!ValueError:math domain error',
    'acos|fffefffffffffffff|!ValueError:math domain error',
    'acos|f3bc79ca10c924223|f3ff921fb54442d18',
    'acos|fbbc79ca10c924223|f3ff921fb54442d18',
    'acos|f3e45798ee2308c3a|f3ff921fb5194fb3c',
    'acos|f4480f0cf064dd592|!ValueError:math domain error',
    'acos|fc480f0cf064dd592|!ValueError:math domain error',
    'acos|f7e37e43c8800759c|!ValueError:math domain error',
    'acos|f400921fb54442d18|!ValueError:math domain error',
    'acos|f3ff921fb54442d18|!ValueError:math domain error',
    'acos|f3fe921fb54442d18|f3fe55bcf3c4a4694',
    'acos|f401921fb54442d18|!ValueError:math domain error',
    'acos|f402921fb54442d18|!ValueError:math domain error',
    'acos|fc00921fb54442d18|!ValueError:math domain error',
    'acos|f4005bf0a8b145769|!ValueError:math domain error',
    'acos|f40862e42fefa39ef|!ValueError:math domain error',
    'acos|f40862e42fefa39f0|!ValueError:math domain error',
    'acos|f408633ce8fb9f87d|!ValueError:math domain error',
    'acos|f408633ce8fb9f87e|!ValueError:math domain error',
    'acos|fc087490a3d70a3d7|!ValueError:math domain error',
    'acos|fc08749999999999a|!ValueError:math domain error',
    'acos|f408fffffcb923a2a|!ValueError:math domain error',
    'acos|f4090000000000000|!ValueError:math domain error',
    'acos|fc090c80000000000|!ValueError:math domain error',
    'acos|fc090cb999999999a|!ValueError:math domain error',
    'acos|fc090cc0000000000|!ValueError:math domain error',
    'acos|fc090cc6666666666|!ValueError:math domain error',
    'acos|f3fefffffffffffff|f3e50000000000000',
    'acos|f3ff0000000000001|!ValueError:math domain error',
    'acos|fbfefffffffffffff|f400921fb52442d18',
    'acos|f3feb000000000000|f3fe2214b84e3200c',
    'acos|f3fd0000000000000|f3ff51700e0c14b25',
    'acos|f3ff4000000000000|!ValueError:math domain error',
    'acos|f4006db6db6db6db7|!ValueError:math domain error',
    'acos|f4018000000000000|!ValueError:math domain error',
    'acos|f403c000000000000|!ValueError:math domain error',
    'acos|f403a800000000000|!ValueError:math domain error',
    'acos|f403b333333333333|!ValueError:math domain error',
    'acos|f4037000000000000|!ValueError:math domain error',
    'acos|f4038000000000000|!ValueError:math domain error',
    'acos|f4065600000000000|!ValueError:math domain error',
    'acos|f406573fae561f647|!ValueError:math domain error',
    'acos|f406573fae561f651|!ValueError:math domain error',
    'acos|f4065800000000000|!ValueError:math domain error',
    'acos|f4069000000000000|!ValueError:math domain error',
    'acos|f4069100000000000|!ValueError:math domain error',
    'acos|fc069100000000000|!ValueError:math domain error',
    'acos|fc069300000000000|!ValueError:math domain error',
    'acos|fc065500000000000|!ValueError:math domain error',
    'acos|fc066880000000000|!ValueError:math domain error',
    'acos|f0003986b3c0cf469|f3ff921fb54442d18',
    'acos|f00045080ae75f218|f3ff921fb54442d18',
    'acos|f8003986b3c0cf469|f3ff921fb54442d18',
    'acos|f4340000000000000|!ValueError:math domain error',
    'acos|fc3e0000000000000|!ValueError:math domain error',
    'acos|f43e0000000000000|!ValueError:math domain error',
    'acos|f3fe6a0902de00d1b|f3fe9220f70dbbd73',
    'acos|f433fffffffffffff|!ValueError:math domain error',
    'acos|f4330000000000002|!ValueError:math domain error',
    'acos|fc1e65a0bc0000000|!ValueError:math domain error',
    'acos|fbfd5e3479e89933c|f3ffeb7a7a3c787a2',
    'acos|f3fee8d50e585425c|f3fd35395cb8de8d0',
    'acos|fbfe30d6e1b2aa618|f4001ab1a77bd093c',
    'acos|fbfc8e5aa6166fad8|f3ffc43cd1ac94c72',
    'acos|fbf87576e5a5f8400|f3ff950aa73360969',
    'acos|fbfda48367373a364|f3fffe74e8ceb1e67',
    'acos|f3fe17d49b652239c|f3fefc316f5207164',
    'acos|f3fe93e636a93daba|f3fe52dc0d35aef84',
    'acos|f3fe095f0145907ee|f3ff06a3695aaec1b',
    'acos|f3fd3f08c535c0404|f3ff4103de8849252',
    'acos|fbfecf916cae79f5e|f4005a003d0705e2d',
    'acos|fbfe46219550b2284|f400217460f411445',
    'acos|fbfe0f7db3922520c|f4001099f77b0242a',
    'acos|f3fe06a5150b0e7c4|f3ff083ab1efe45f0',
    'acos|fbfdb377436d33230|f40001492820b669c',
    'acos|f3fe22a062436727e|f3feef3131bd26c5c',
    'acos|f3fd88fe312373a2c|f3ff2d49d28e8a7ac',
    'acos|f3fe867730ae34e66|f3fe6827f65183938',
    'acos|fbfeaa47d13fa20c4|f40046fb4dc47c5a4',
    'acos|fbfc705fd94d26d70|f3ffc06c323c16112',
    'acos|f3fe2639b299cb62c|f3feeacecb9bb1bf5',
    'acos|f3fe5dab2ea4e5310|f3fea354ee7f41640',
    'acos|fbfdd1dda0482ebc8|f400058498b1f35b6',
    'acos|fbfd00b34a573d758|f3ffd2fda877f7512',
    'acos|f3feae1d9601bc4e4|f3fe2592b9b6c265c',
    'acos|f3ee499dd051102f5|f3ff921f10755aa8f',
    'acos|f3bee4e169a20e7e6|f3ff921fb54442d18',
    'acos|fbda3ed769f52a7e4|f3ff921fb5444cc84',
    'acos|f3bf61f4ad99baea0|f3ff921fb54442d18',
    'acos|f3e579c1df9789290|f3ff921fb4e5d259a',
    'acos|f3a1109fff2f6ff4f|f3ff921fb54442d18',
    'acos|f3b912a41eb072576|f3ff921fb54442d18',
    'acos|fbf359e071d5e42b8|f3ff9235534b66c37',
    'acos|fbb1057523ba47955|f3ff921fb54442d18',
    'acos|fbabe7b6335ec93d2|f3ff921fb54442d18',
    'acos|f39a140dcc0ce3f16|f3ff921fb54442d18',
    'acos|f3e9ae6c8888889d2|f3ff921fae8a90af6',
    'acos|f3e423d0b6a1d9035|f3ff921fb51fc8bab',
    'acos|fbaec5e37fec5275b|f3ff921fb54442d18',
    'acos|f3a8017382b2a4dc1|f3ff921fb54442d18',
    'acos|f3f0328d7f4ea5148|f3ff921d50294431f',
    'acos|f3a03bdf5601c071f|f3ff921fb54442d18',
    'acos|fbfb1581dfb2e41f7|f3ffa37b3aa2558f8',
    'acos|fbe12da022cfa629c|f3ff921fb548f9521',
    'acos|fbf4b52ccf90af5f0|f3ff92565ade9f25f',
    'acos|f3e11122a05cf6a8c|f3ff921fb53ffe470',
    'acos|f3bb9dba113b48f24|f3ff921fb54442d18',
    'acos|f3edcec05d8dd8020|f3ff921f41942b6e1',
    'acos|f3f452d2d73f5f2b8|f3ff91f55ae9296fb',
    'acos|f3b9670fa80c1b11a|f3ff921fb54442d18',
    'atan|f0000000000000000|f0000000000000000',
    'atan|f8000000000000000|f8000000000000000',
    'atan|f7ff0000000000000|f3ff921fb54442d18',
    'atan|ffff0000000000000|fbff921fb54442d18',
    'atan|nan|nan',
    'atan|f3ff0000000000000|f3fe921fb54442d18',
    'atan|fbff0000000000000|fbfe921fb54442d18',
    'atan|f3fe0000000000000|f3fddac670561bb4f',
    'atan|fbfe0000000000000|fbfddac670561bb4f',
    'atan|f4000000000000000|f3ff1b6e192ebbe44',
    'atan|fc000000000000000|fbff1b6e192ebbe44',
    'atan|f3ff8000000000000|f3fef730bd281f69b',
    'atan|fbff8000000000000|fbfef730bd281f69b',
    'atan|f4008000000000000|f3ff3fc176b7a8560',
    'atan|fc008000000000000|fbff3fc176b7a8560',
    'atan|f4024000000000000|f3ff789bd2c160054',
    'atan|f4059000000000000|f3ff8f905eb2def22',
    'atan|f408f400000000000|f3ff91de2c0e658bd',
    'atan|f0000000000000001|f0000000000000001',
    'atan|f8000000000000001|f8000000000000001',
    'atan|f0010000000000000|f0010000000000000',
    'atan|f8010000000000000|f8010000000000000',
    'atan|f7fefffffffffffff|f3ff921fb54442d18',
    'atan|fffefffffffffffff|fbff921fb54442d18',
    'atan|f3bc79ca10c924223|f3bc79ca10c924223',
    'atan|fbbc79ca10c924223|fbbc79ca10c924223',
    'atan|f3e45798ee2308c3a|f3e45798ee2308c3a',
    'atan|f4480f0cf064dd592|f3ff921fb54442d18',
    'atan|fc480f0cf064dd592|fbff921fb54442d18',
    'atan|f7e37e43c8800759c|f3ff921fb54442d18',
    'atan|f400921fb54442d18|f3ff433b8a322ddd3',
    'atan|f3ff921fb54442d18|f3ff00fe987ed02ff',
    'atan|f3fe921fb54442d18|f3fe54e04c05d06a0',
    'atan|f401921fb54442d18|f3ff69b8154baf42e',
    'atan|f402921fb54442d18|f3ff7dcb7c5c399ec',
    'atan|fc00921fb54442d18|fbff433b8a322ddd3',
    'atan|f4005bf0a8b145769|f3ff37e1637253389',
    'atan|f40862e42fefa39ef|f3ff91c3602aaf162',
    'atan|f40862e42fefa39f0|f3ff91c3602aaf162',
    'atan|f408633ce8fb9f87d|f3ff91c3773a2f9b4',
    'atan|f408633ce8fb9f87e|f3ff91c3773a2f9b4',
    'atan|fc087490a3d70a3d7|fbff91c7c174c184b',
    'atan|fc08749999999999a|fbff91c7c39232c2b',
    'atan|f408fffffcb923a2a|f3ff91dfb5452f4b4',
    'atan|f4090000000000000|f3ff91dfb5459826d',
    'atan|fc090c80000000000|fbff91e2b006f74c2',
    'atan|fc090cb999999999a|fbff91e2bd1b4e888',
    'atan|fc090cc0000000000|fbff91e2be8effa11',
    'atan|fc090cc6666666666|fbff91e2c0029f062',
    'atan|f3fefffffffffffff|f3fe921fb54442d18',
    'atan|f3ff0000000000001|f3fe921fb54442d19',
    'atan|fbfefffffffffffff|fbfe921fb54442d18',
    'atan|f3feb000000000000|f3fe66d663923e087',
    'atan|f3fd0000000000000|f3fcf5b75f92c80dd',
    'atan|f3ff4000000000000|f3fecac7c57846f9e',
    'atan|f4006db6db6db6db7|f3ff3bef63199bba3',
    'atan|f4018000000000000|f3ff67d8863bc99bd',
    'atan|f403c000000000000|f3ff88fc218ace9db',
    'atan|f403a800000000000|f3ff8877d307f1995',
    'atan|f403b333333333333|f3ff88b7618829bac',
    'atan|f4037000000000000|f3ff87001c35928d4',
    'atan|f4038000000000000|f3ff87769eb8e956b',
    'atan|f4065600000000000|f3ff90a07602c2e72',
    'atan|f406573fae561f647|f3ff90a1daef8af68',
    'atan|f406573fae561f651|f3ff90a1daef8af68',
    'atan|f4065800000000000|f3ff90a2b06984324',
    'atan|f4069000000000000|f3ff90d807e2bc3c6',
    'atan|f4069100000000000|f3ff90d8d9129ba6d',
    'atan|fc069100000000000|fbff90d8d9129ba6d',
    'atan|fc069300000000000|fbff90da785513273',
    'atan|fc065500000000000|fbff909f564d13b58',
    'atan|fc066880000000000|fbff90b420bd833c6',
    'atan|f0003986b3c0cf469|f0003986b3c0cf469',
    'atan|f00045080ae75f218|f00045080ae75f218',
    'atan|f8003986b3c0cf469|f8003986b3c0cf469',
    'atan|f4340000000000000|f3ff921fb54442d18',
    'atan|fc3e0000000000000|fbff921fb54442d18',
    'atan|f43e0000000000000|f3ff921fb54442d18',
    'atan|f3fe6a0902de00d1b|f3fe3b1f9056c2290',
    'atan|f433fffffffffffff|f3ff921fb54442d18',
    'atan|f4330000000000002|f3ff921fb54442d17',
    'atan|fc1e65a0bc0000000|fbff921fb542d4508',
    'atan|f8c2b4e0cc6fe41ce|f8c2b4e0cc6fe41ce',
    'atan|f2bb16f90ddb43f49|f2bb16f90ddb43f49',
    'atan|f7c07b7c5ee524bd1|f3ff921fb54442d18',
    'atan|fb9120dac67185073|fb9120dac67185073',
    'atan|fba1fc759ec22bef0|fba1fc759ec22bef0',
    'atan|fb4c63598880e4726|fb4c63598880e4726',
    'atan|f1875bab14497394f|f1875bab14497394f',
    'atan|f1a1a2b43ea353cba|f1a1a2b43ea353cba',
    'atan|f39e683be8cffae54|f39e683be8cffae54',
    'atan|f41529328c061af5e|f3ff921fb1d2352a6',
    'atan|fcc1a38584ec84a6b|fbff921fb54442d18',
    'atan|fd6a6a2cea8327af3|fbff921fb54442d18',
    'atan|fd6906b66573a2f64|fbff921fb54442d18',
    'atan|f2de318193a5f84b6|f2de318193a5f84b6',
    'atan|fa41bb6c8069eb731|fa41bb6c8069eb731',
    'atan|f0355bcbb207c342d|f0355bcbb207c342d',
    'atan|f41b2455eedd01442|f3ff921fb5363feda',
    'atan|f5b57c8853df59774|f3ff921fb54442d18',
    'atan|f5fdd73e5acba35c2|f3ff921fb54442d18',
    'atan|f0a4a27a30fcfb3b6|f0a4a27a30fcfb3b6',
    'atan|fa89bd1d73c46e93d|fa89bd1d73c46e93d',
    'atan|f5e367203268d9c0f|f3ff921fb54442d18',
    'atan|f99f61717183e6864|f99f61717183e6864',
    'atan|fdae73bbe917b7484|fbff921fb54442d18',
    'atan|fe469aee8558bc59d|fbff921fb54442d18',
    'atan|fc04175250254170b|fbff8acb373c3cb52',
    'atan|fc03a60ce692b571e|fbff886c6aacaa718',
    'atan|f402aaef5815d10b8|f3ff7ef8c3adbfdd6',
    'atan|fc038eb2ddfc413be|fbff87db1f5cc85b3',
    'atan|fc033f6b2eb70dd86|fbff854faf9eb1810',
    'atan|f4039d5e93ea9a40c|f3ff883851632e8d9',
    'atan|f400dcd477f26b860|f3ff4efc72331fe97',
    'atan|f4043321f89fcf2cc|f3ff8b750da74eafd',
    'atan|f4031f554028e0492|f3ff83e221e8b1e8a',
    'atan|f403163296e4dc478|f3ff836aadca3357b',
    'atan|f4022355d879cad94|f3ff761e094552140',
    'atan|fc02fa0ed84f55338|fbff81f51fbff65fe',
    'atan|f403e6ba5d8bc5808|f3ff89b6259534f25',
    'atan|f4042ee03e5e92712|f3ff8b5d140ec2623',
    'atan|f403a02d2d2933f50|f3ff884966d781a8c',
    'atan|f4042d7f86d50f3f8|f3ff8b552c5fde8d2',
    'atan|f4018fa8c0e053bd8|f3ff69795bc8053cd',
    'atan|f404208c7786e1b28|f3ff8b0730d136f9d',
    'atan|f40198da163c8fed0|f3ff6a5f8d607289c',
    'atan|fc034300ec5336978|fbff857407c0ac725',
    'atan|f401f8975a042a718|f3ff71d3935298770',
    'atan|f4035d7492dd80d9c|f3ff86693396c6f3c',
    'atan|f403b6d2359221a98|f3ff88cb3c9924fec',
    'atan|fc0133f29d29e9ff8|fbff5daab0e2c8030',
    'atan|fc0379423252521fa|fbff8745e9143815f',
    'atan|f3ae256ece33f65af|f3ae256ece33f65af',
    'atan|f3cb7e8fea73bd95a|f3cb7e8fea73bd95a',
    'atan|fbbf4dde12d8e29a5|fbbf4dde12d8e29a5',
    'atan|fbf04e9585d7ec96f|fbf04e9585d4f28e2',
    'atan|f3e6fb9128e11283f|f3e6fb9128e112835',
    'atan|fbc5fad46d7a103d1|fbc5fad46d7a103d1',
    'atan|fbb03ef4ed638fcec|fbb03ef4ed638fcec',
    'atan|fbb579b656e7bd454|fbb579b656e7bd454',
    'atan|fbe44f7b822b6e458|fbe44f7b822b6e458',
    'atan|f3bc2c95bfd42dde3|f3bc2c95bfd42dde3',
    'atan|fbd6eea0210d2ac4b|fbd6eea0210d2ac4b',
    'atan|f3ade33e3a8f1b2c0|f3ade33e3a8f1b2c0',
    'atan|fbb9022aac3c58fa0|fbb9022aac3c58fa0',
    'atan|f3c9557cb6b33b961|f3c9557cb6b33b961',
    'atan|fbf603f1cec7e6467|fbf603f1b87237c62',
    'atan|f3abb04e00d945989|f3abb04e00d945989',
    'atan|f3e5d6bbf13646bfd|f3e5d6bbf13646bfb',
    'atan|f39e023cc4da9f482|f39e023cc4da9f482',
    'atan|fb9af1e17bc54065e|fb9af1e17bc54065e',
    'atan|f3a12aa9d92ead8bf|f3a12aa9d92ead8bf',
    'atan|f3b93939034f77d83|f3b93939034f77d83',
    'atan|fb9bca63f293876a0|fb9bca63f293876a0',
    'atan|fbbadb77600876497|fbbadb77600876497',
    'atan|f3f41632430fc8360|f3f416324159be2ee',
    'atan|f3e78056b5d9780c4|f3e78056b5d9780b2',
    'sinh|f0000000000000000|f0000000000000000',
    'sinh|f8000000000000000|f8000000000000000',
    'sinh|f7ff0000000000000|f7ff0000000000000',
    'sinh|ffff0000000000000|ffff0000000000000',
    'sinh|nan|nan',
    'sinh|f3ff0000000000000|f3ff2cd9fc44eb982',
    'sinh|fbff0000000000000|fbff2cd9fc44eb982',
    'sinh|f3fe0000000000000|f3fe0acd00fe63b97',
    'sinh|fbfe0000000000000|fbfe0acd00fe63b97',
    'sinh|f4000000000000000|f400d03cf63b6e1a0',
    'sinh|fc000000000000000|fc00d03cf63b6e1a0',
    'sinh|f3ff8000000000000|f400108c3aabd6a60',
    'sinh|fbff8000000000000|fc00108c3aabd6a60',
    'sinh|f4008000000000000|f40240926e70949ae',
    'sinh|fc008000000000000|fc0240926e70949ae',
    'sinh|f4024000000000000|f40c5829dced69992',
    'sinh|f4059000000000000|f48e3494a9b171bf5',
    'sinh|f408f400000000000|!OverflowError:math range error',
    'sinh|f0000000000000001|f0000000000000001',
    'sinh|f8000000000000001|f8000000000000001',
    'sinh|f0010000000000000|f0010000000000000',
    'sinh|f8010000000000000|f8010000000000000',
    'sinh|f7fefffffffffffff|!OverflowError:math range error',
    'sinh|fffefffffffffffff|!OverflowError:math range error',
    'sinh|f3bc79ca10c924223|f3bc79ca10c924223',
    'sinh|fbbc79ca10c924223|fbbc79ca10c924223',
    'sinh|f3e45798ee2308c3a|f3e45798ee2308c3b',
    'sinh|f4480f0cf064dd592|!OverflowError:math range error',
    'sinh|fc480f0cf064dd592|!OverflowError:math range error',
    'sinh|f7e37e43c8800759c|!OverflowError:math range error',
    'sinh|f400921fb54442d18|f402718f45d72e672',
    'sinh|f3ff921fb54442d18|f4002690f661dd820',
    'sinh|f3fe921fb54442d18|f3febcc270b522736',
    'sinh|f401921fb54442d18|f4070bbeb1603926a',
    'sinh|f402921fb54442d18|f4101807d40a5fb0a',
    'sinh|fc00921fb54442d18|fc02718f45d72e672',
    'sinh|f4005bf0a8b145769|f401e2d3246d48e6f',
    'sinh|f40862e42fefa39ef|f7fdfffffffffff2a',
    'sinh|f40862e42fefa39f0|f7fe0000000000196',
    'sinh|f408633ce8fb9f87d|f7feffffffffffd3b',
    'sinh|f408633ce8fb9f87e|!OverflowError:math range error',
    'sinh|fc087490a3d70a3d7|!OverflowError:math range error',
    'sinh|fc08749999999999a|!OverflowError:math range error',
    'sinh|f408fffffcb923a2a|!OverflowError:math range error',
    'sinh|f4090000000000000|!OverflowError:math range error',
    'sinh|fc090c80000000000|!OverflowError:math range error',
    'sinh|fc090cb999999999a|!OverflowError:math range error',
    'sinh|fc090cc0000000000|!OverflowError:math range error',
    'sinh|fc090cc6666666666|!OverflowError:math range error',
    'sinh|f3fefffffffffffff|f3ff2cd9fc44eb982',
    'sinh|f3ff0000000000001|f3ff2cd9fc44eb984',
    'sinh|fbfefffffffffffff|fbff2cd9fc44eb982',
    'sinh|f3feb000000000000|f3fee51d153814000',
    'sinh|f3fd0000000000000|f3fd02accd9d08102',
    'sinh|f3ff4000000000000|f3ff9a175e6cbafe6',
    'sinh|f4006db6db6db6db7|f40215ab1cba60383',
    'sinh|f4018000000000000|f406936d22f67c805',
    'sinh|f403c000000000000|f42650bba3796379a',
    'sinh|f403a800000000000|f4242c8a86d70c9e9',
    'sinh|f403b333333333333|f4252e9b954f829aa',
    'sinh|f4037000000000000|f41f226af33b1fdc1',
    'sinh|f4038000000000000|f4208ab7fb5475fb7',
    'sinh|f4065600000000000|f4f4a01e6ff52efb1',
    'sinh|f406573fae561f647|f4f58476d05e4c8db',
    'sinh|f406573fae561f651|f4f58476d05e4d071',
    'sinh|f4065800000000000|f4f61ac8383f35fbd',
    'sinh|f4069000000000000|f51e73f60ea79f5b9',
    'sinh|f4069100000000000|f51f32a150cbd140c',
    'sinh|fc069100000000000|fd1f32a150cbd140c',
    'sinh|fc069300000000000|fd20a0c0e9ce35791',
    'sinh|fc065500000000000|fcf3f8c719c2b477d',
    'sinh|fc066880000000000|fd020841019735e00',
    'sinh|f0003986b3c0cf469|f0003986b3c0cf469',
    'sinh|f00045080ae75f218|f00045080ae75f218',
    'sinh|f8003986b3c0cf469|f8003986b3c0cf469',
    'sinh|f4340000000000000|!OverflowError:math range error',
    'sinh|fc3e0000000000000|!OverflowError:math range error',
    'sinh|f43e0000000000000|!OverflowError:math range error',
    'sinh|f3fe6a0902de00d1b|f3fe88f7ac593892c',
    'sinh|f433fffffffffffff|!OverflowError:math range error',
    'sinh|f4330000000000002|!OverflowError:math range error',
    'sinh|fc1e65a0bc0000000|!OverflowError:math range error',
    'sinh|f4042952bb4c2f432|f43388fc55aafdd41',
    'sinh|f4034c0111a116b86|f41be9e27f0ae6361',
    'sinh|fc00a842006601be0|fc02b7901409b6df2',
    'sinh|f402f895c82dc4078|f414ae303f2fd71fb',
    'sinh|fc00d1fd645441040|fc0330b0e7f65c822',
    'sinh|fc0425c0e5967fd76|fc32f70faefc0bfd1',
    'sinh|f402a11f921c0ecd4|f410bf7ae7299d27f',
    'sinh|f403275da536e888a|f4188ce9597e3446b',
    'sinh|fc040ce52782dbebf|fc2e67f6d4f26a797',
    'sinh|fc040cbf8749230bd|fc2e61694aee29317',
    'sinh|fbfb492b79db6d000|fbfb498635b6080ee',
    'sinh|fc03621e8dda8d1e6|fc1de7e1e386556ee',
    'sinh|f403d238b89685c50|f42806eb1d3557e5b',
    'sinh|fc03ba058b9c42276|fc25cf7e34389b858',
    'sinh|f403e4293de1c2d20|f42993653f3f66187',
    'sinh|f4042e1be6745ab26|f434656625cf1f9e5',
    'sinh|f4011459627a85690|f4042c1643d84abc2',
    'sinh|fc012de6a7359a4f8|fc04bf6250ac569e1',
    'sinh|f403a295b6eec7ce4|f423ac7f2b9e3e8b9',
    'sinh|fc03b74b2e2eed87c|fc2586d6697e5de00',
    'sinh|f4040012d4337045e|f42c21eb37971f8bb',
    'sinh|fc03edefdbf9e98f2|fc2a73942ac7a0092',
    'sinh|fc038f70e2b49fd22|fc2203075969ca637',
    'sinh|fc03a3431127681bc|fc23bf055f6bfbc1e',
    'sinh|fc041b140d407a45a|fc3108edd7a77d1c7',
    'sinh|f4075d542e772725c|f5f5f73228dddafa1',
    'sinh|f4049457958ce9dd0|f446e3a47ff62656d',
    'sinh|f403d8adc7881d600|f42889a265e9b7afa',
    'sinh|f4082c19c457b489a|f75fe02f43700e337',
    'sinh|fc07e59ea56cc7143|feba84553334bf1dd',
    'sinh|fc066a203bcbf7e30|fd0329e37a1f6a587',
    'sinh|fc073756977c18b3b|fdbf1f3f3905c1f26',
    'sinh|fc0846168849dfcf1|ffaadac8f0f20437c',
    'sinh|f4064ab9462468e90|f4ec7b2e262fd8770',
    'sinh|fc0548b2abaf63db0|fc7477835667c9261',
    'sinh|fc080036273db31bc|fee134bc2df86b65c',
    'sinh|fc07c456c3d97a87e|fe8a80937a3661bdb',
    'sinh|fc070bc2a23cc1779|fd803a6569a506cda',
    'sinh|fc04f5fc788eeeaf0|fc5870c869852e857',
    'sinh|f40815cb832df77ce|f71f75fd3453fea6f',
    'sinh|f4082b64a559a4dea|f75dd297bafe5489d',
    'sinh|f40834146b9fe69f0|f776e7da8b91f3669',
    'sinh|fc0863068933fc003|fffe4ecc3a2e63cc5',
    'sinh|fc076b8919d549aa6|fe0a62d16f001591e',
    'sinh|fc045477a6ac5b5e0|fc3b5184f342de0b6',
    'sinh|f408422bc2178b756|f79f8106510d41e16',
    'sinh|fc084e2519d75645c|ffc219c91d030f2f9',
    'sinh|f4073335fa96acc10|f5b9286f9e7e7156b',
    'sinh|fc06fd586cbd5106c|fd6d5555f828062e1',
    'sinh|fc08146b5c572d7bf|ff1b7e147bce8dd83',
    'sinh|f3e3a484a74ab12b6|f3e3a484a74ab12b6',
    'sinh|fbc2268184c24adb0|fbc2268184c24adb0',
    'sinh|fbfb056e62f8b4f93|fbfb059bd60dedcdb',
    'sinh|fbcb075ef1933d4c1|fbcb075ef1933d4c1',
    'sinh|f39afb77d3596b9fa|f39afb77d3596b9fa',
    'sinh|f3e356efd335b0d7a|f3e356efd335b0d7b',
    'sinh|fbd5e685d1fe5a712|fbd5e685d1fe5a712',
    'sinh|f3a4fbe9a57665487|f3a4fbe9a57665487',
    'sinh|f3a6c63a36c595948|f3a6c63a36c595948',
    'sinh|f3ae69b7645de4e2d|f3ae69b7645de4e2d',
    'sinh|fb9b0ea3a4da22930|fb9b0ea3a4da22930',
    'sinh|f3e0a9b7396c38854|f3e0a9b7396c38854',
    'sinh|fbf44ca0bb9716b56|fbf44ca0bd0d763c2',
    'sinh|f3cc68b05b3cb1bb0|f3cc68b05b3cb1bb0',
    'sinh|fbe350c1b741b837f|fbe350c1b741b837f',
    'sinh|f3fa3116e42cb71a3|f3fa3128f27f90b37',
    'sinh|fba0377a00bb9c2bb|fba0377a00bb9c2bb',
    'sinh|f3c931e5fd9681f2d|f3c931e5fd9681f2d',
    'sinh|f39a9cb6589117015|f39a9cb6589117015',
    'sinh|f3e023a98a5424040|f3e023a98a5424040',
    'sinh|f3fab168b0dcd819d|f3fab19c7586e616b',
    'sinh|f3bf8e5ed1ae4c40b|f3bf8e5ed1ae4c40b',
    'sinh|fbaeee4a0e4676bbd|fbaeee4a0e4676bbd',
    'sinh|fbb801b449e8faded|fbb801b449e8faded',
    'sinh|f3a3efc4c4c5723f6|f3a3efc4c4c5723f6',
    'cosh|f0000000000000000|f3ff0000000000000',
    'cosh|f8000000000000000|f3ff0000000000000',
    'cosh|f7ff0000000000000|f7ff0000000000000',
    'cosh|ffff0000000000000|f7ff0000000000000',
    'cosh|nan|nan',
    'cosh|f3ff0000000000000|f3ff8b07551d9f550',
    'cosh|fbff0000000000000|f3ff8b07551d9f550',
    'cosh|f3fe0000000000000|f3ff20ac1862ae8d0',
    'cosh|fbfe0000000000000|f3ff20ac1862ae8d0',
    'cosh|f4000000000000000|f400e18fa0df2d9bc',
    'cosh|fc000000000000000|f400e18fa0df2d9bc',
    'cosh|f3ff8000000000000|f4002d1bc21e22022',
    'cosh|fbff8000000000000|f4002d1bc21e22022',
    'cosh|f4008000000000000|f402422a497d6185e',
    'cosh|fc008000000000000|f402422a497d6185e',
    'cosh|f4024000000000000|f40c5829dd053712e',
    'cosh|f4059000000000000|f48e3494a9b171bf5',
    'cosh|f408f400000000000|!OverflowError:math range error',
    'cosh|f0000000000000001|f3ff0000000000000',
    'cosh|f8000000000000001|f3ff0000000000000',
    'cosh|f0010000000000000|f3ff0000000000000',
    'cosh|f8010000000000000|f3ff0000000000000',
    'cosh|f7fefffffffffffff|!OverflowError:math range error',
    'cosh|fffefffffffffffff|!OverflowError:math range error',
    'cosh|f3bc79ca10c924223|f3ff0000000000000',
    'cosh|fbbc79ca10c924223|f3ff0000000000000',
    'cosh|f3e45798ee2308c3a|f3ff0000000000000',
    'cosh|f4480f0cf064dd592|!OverflowError:math range error',
    'cosh|fc480f0cf064dd592|!OverflowError:math range error',
    'cosh|f7e37e43c8800759c|!OverflowError:math range error',
    'cosh|f400921fb54442d18|f40272f147fee4000',
    'cosh|f3ff921fb54442d18|f400412cc2a8d4e9e',
    'cosh|f3fe921fb54442d18|f3ff531994ce525b9',
    'cosh|f401921fb54442d18|f4070bbf2bc2b69c6',
    'cosh|f402921fb54442d18|f4101807d40a7cf1a',
    'cosh|fc00921fb54442d18|f40272f147fee4000',
    'cosh|f4005bf0a8b145769|f401e70c4a4f41685',
    'cosh|f40862e42fefa39ef|f7fdfffffffffff2a',
    'cosh|f40862e42fefa39f0|f7fe0000000000196',
    'cosh|f408633ce8fb9f87d|f7feffffffffffd3b',
    'cosh|f408633ce8fb9f87e|!OverflowError:math range error',
    'cosh|fc087490a3d70a3d7|!OverflowError:math range error',
    'cosh|fc08749999999999a|!OverflowError:math range error',
    'cosh|f408fffffcb923a2a|!OverflowError:math range error',
    'cosh|f4090000000000000|!OverflowError:math range error',
    'cosh|fc090c80000000000|!OverflowError:math range error',
    'cosh|fc090cb999999999a|!OverflowError:math range error',
    'cosh|fc090cc0000000000|!OverflowError:math range error',
    'cosh|fc090cc6666666666|!OverflowError:math range error',
    'cosh|f3fefffffffffffff|f3ff8b07551d9f550',
    'cosh|f3ff0000000000001|f3ff8b07551d9f552',
    'cosh|fbfefffffffffffff|f3ff8b07551d9f550',
    'cosh|f3feb000000000000|f3ff60a9394bc5e38',
    'cosh|f3fd0000000000000|f3ff080ab05ca6146',
    'cosh|f3ff4000000000000|f3ffe36fbf49645fa',
    'cosh|f4006db6db6db6db7|f402178199a90f845',
    'cosh|f4018000000000000|f406936e67db9b919',
    'cosh|f403c000000000000|f42650bba3796379a',
    'cosh|f403a800000000000|f4242c8a86d70c9e9',
    'cosh|f403b333333333333|f4252e9b954f829aa',
    'cosh|f4037000000000000|f41f226af33b1fdc1',
    'cosh|f4038000000000000|f4208ab7fb5475fb7',
    'cosh|f4065600000000000|f4f4a01e6ff52efb1',
    'cosh|f406573fae561f647|f4f58476d05e4c8db',
    'cosh|f406573fae561f651|f4f58476d05e4d071',
    'cosh|f4065800000000000|f4f61ac8383f35fbd',
    'cosh|f4069000000000000|f51e73f60ea79f5b9',
    'cosh|f4069100000000000|f51f32a150cbd140c',
    'cosh|fc069100000000000|f51f32a150cbd140c',
    'cosh|fc069300000000000|f520a0c0e9ce35791',
    'cosh|fc065500000000000|f4f3f8c719c2b477d',
    'cosh|fc066880000000000|f5020841019735e00',
    'cosh|f0003986b3c0cf469|f3ff0000000000000',
    'cosh|f00045080ae75f218|f3ff0000000000000',
    'cosh|f8003986b3c0cf469|f3ff0000000000000',
    'cosh|f4340000000000000|!OverflowError:math range error',
    'cosh|fc3e0000000000000|!OverflowError:math range error',
    'cosh|f43e0000000000000|!OverflowError:math range error',
    'cosh|f3fe6a0902de00d1b|f3ff42b5ce357f0d4',
    'cosh|f433fffffffffffff|!OverflowError:math range error',
    'cosh|f4330000000000002|!OverflowError:math range error',
    'cosh|fc1e65a0bc0000000|!OverflowError:math range error',
    'cosh|f40432b368502f212|f4353d3f7d4682736',
    'cosh|fc031d078b7729fa6|f417a01078cc1fd9f',
    'cosh|f4028cb75c737c874|f40fd8fb8325cffa0',
    'cosh|f403390bd04520126|f41a2b9902873854b',
    'cosh|fc0407df1d20a6e0d|f42d803708c4bb783',
    'cosh|fc03b7f44ff168d5f|f425975056c583ff2',
    'cosh|fc040e1e33ec16a2f|f42ea36a2c011c7b3',
    'cosh|f4005c4ef2d6ee9f0|f401e87079535dc3b',
    'cosh|f403abe72ea856bf8|f4247f9241bf70284',
    'cosh|fc04029eafdb97962|f42c8e92b8bee7dca',
    'cosh|f403444098043f0c8|f41b2dc6347b62d53',
    'cosh|f403b30ccc45942a4|f4252bc8ae01dad89',
    'cosh|fbff3c525c68ec300|f3ffdd980a7b02b1d',
    'cosh|f403cf681d658935c|f427b901e64b92c09',
    'cosh|f40362b187b77f6b0|f41df9b4f49419cbd',
    'cosh|f4016083a0a403b38|f405ed56e7a1cc341',
    'cosh|f4030b75ca74129c4|f4161585cdfa708ec',
    'cosh|f4039b5cc7b204624|f42310d6df606a6af',
    'cosh|f4027ae84a3cda404|f40f0f1c9b753bc29',
    'cosh|fc009dda3ff49c190|f40296693df2f19fe',
    'cosh|f4009e877867b29b0|f402988efb1890cea',
    'cosh|f4005088c81d5dca0|f401bde710efa5cc1',
    'cosh|fbff692bcbfd8ea00|f40015f83c6ae1129',
    'cosh|f402d4c20164a6a58|f41318d5e0eabbcf3',
    'cosh|fc026c1743d0ba49e|f40e55441eca62232',
    'cosh|fc0803f1d6a889db6|f6ec0786e1aabc08e',
    'cosh|f40438b9397980bd0|f43650c31e5489f00',
    'cosh|fc058d93466829230|f48d509ea690662ed',
    'cosh|f40445627ff0912d0|f43899d3dcf79e44e',
    'cosh|fc0780af03f35c0da|f628f95f0ed207020',
    'cosh|fc062e21ead24f3c0|f4d7ec00a83b7c7e8',
    'cosh|f4066642179593c60|f50058915f159ab02',
    'cosh|f4066aa394624f294|f503810120a15751f',
    'cosh|f407a9b6e43b53140|f664213b5a9db0b83',
    'cosh|fc0742f9f36df7bb7|f5cff0c2d5c1c5984',
    'cosh|f4080457e65e0d6fc|f6ed24785b888b148',
    'cosh|f4076669f0bcb18bc|f6030ef1d727c121e',
    'cosh|fc07220465852512e|f5a053480e1d09b62',
    'cosh|f40858eb53c8aedb6|f7e12b88a539bb5d1',
    'cosh|f40809e396264a6bc|f6fd24bf4cb052030',
    'cosh|fc083869121619438|f78357ed8ea6326dc',
    'cosh|fc082ccc7edb61330|f761e505827d3c28f',
    'cosh|fc081a895be7147ad|f72d2bde365d2fcc9',
    'cosh|fc081fa7cb366fd7a|f73bff5989e01a086',
    'cosh|f4026ac0ed9b80700|f40e474c7abcb5c64',
    'cosh|fc0801d736a9637ae|f6e5f5c9c14b4dfb9',
    'cosh|f407b54fe29ed91c0|f674e0586b1dd5aa2',
    'cosh|f4036734bd31b09a0|f41e4f3d2879e79d2',
    'cosh|f4069b7c8a7bf7508|f526c56fd697ac581',
    'cosh|f407a1525b110f01c|f6580c588ccc156f2',
    'cosh|fbbed562e2a2b45dd|f3ff0000000000000',
    'cosh|f3ae5696a01bf2201|f3ff0000000000000',
    'cosh|fbe68338fe9ea93f6|f3ff0000000000005',
    'cosh|fbb4c7795db513566|f3ff0000000000000',
    'cosh|fbb669f5eb9cacad0|f3ff0000000000000',
    'cosh|f3cc37378b8db913e|f3ff0000000000000',
    'cosh|f3bb480df5199f210|f3ff0000000000000',
    'cosh|f3bdbbec41bfbb4a8|f3ff0000000000000',
    'cosh|f3ad9dadb45e0c66a|f3ff0000000000000',
    'cosh|fbcc916220b16e007|f3ff0000000000000',
    'cosh|f3df248fa4e2f8c8f|f3ff0000000000000',
    'cosh|f39c32058d8c4c219|f3ff0000000000000',
    'cosh|fbeaba15118859154|f3ff00000000005f7',
    'cosh|fbd538402abb036e5|f3ff0000000000000',
    'cosh|fb9b314afd202bfe9|f3ff0000000000000',
    'cosh|fba4d0c1d3fbaa541|f3ff0000000000000',
    'cosh|f3f7587fa8ba6f5a4|f3ff0000e7cbcd89d',
    'cosh|fbbb90f89ac2003ef|f3ff0000000000000',
    'cosh|fba6b51a72de70322|f3ff0000000000000',
    'cosh|fbf46a4371b358e75|f3ff0000040145a15',
    'cosh|f3b4998d9a23b5efb|f3ff0000000000000',
    'cosh|fba45aea86becce24|f3ff0000000000000',
    'cosh|fbed10ecce4d8b0bc|f3ff000000000917c',
    'cosh|fbc474027d52e1a58|f3ff0000000000000',
    'cosh|f3dbf21cf77d31a30|f3ff0000000000000',
    'tanh|f0000000000000000|f0000000000000000',
    'tanh|f8000000000000000|f8000000000000000',
    'tanh|f7ff0000000000000|f3ff0000000000000',
    'tanh|ffff0000000000000|fbff0000000000000',
    'tanh|nan|nan',
    'tanh|f3ff0000000000000|f3fe85efab514f394',
    'tanh|fbff0000000000000|fbfe85efab514f394',
    'tanh|f3fe0000000000000|f3fdd9353d7568af3',
    'tanh|fbfe0000000000000|fbfdd9353d7568af3',
    'tanh|f4000000000000000|f3feed9505e1bc3d4',
    'tanh|fc000000000000000|fbfeed9505e1bc3d4',
    'tanh|f3ff8000000000000|f3fecf6f9786df577',
    'tanh|fbff8000000000000|fbfecf6f9786df577',
    'tanh|f4008000000000000|f3fefd77d111a0b00',
    'tanh|fc008000000000000|fbfefd77d111a0b00',
    'tanh|f4024000000000000|f3feffffffdc96f35',
    'tanh|f4059000000000000|f3ff0000000000000',
    'tanh|f408f400000000000|f3ff0000000000000',
    'tanh|f0000000000000001|f0000000000000001',
    'tanh|f8000000000000001|f8000000000000001',
    'tanh|f0010000000000000|f0010000000000000',
    'tanh|f8010000000000000|f8010000000000000',
    'tanh|f7fefffffffffffff|f3ff0000000000000',
    'tanh|fffefffffffffffff|fbff0000000000000',
    'tanh|f3bc79ca10c924223|f3bc79ca10c924223',
    'tanh|fbbc79ca10c924223|fbbc79ca10c924223',
    'tanh|f3e45798ee2308c3a|f3e45798ee2308c3a',
    'tanh|f4480f0cf064dd592|f3ff0000000000000',
    'tanh|fc480f0cf064dd592|fbff0000000000000',
    'tanh|f7e37e43c8800759c|f3ff0000000000000',
    'tanh|f400921fb54442d18|f3fefe175fa292810',
    'tanh|f3ff921fb54442d18|f3fed594fdae482ba',
    'tanh|f3fe921fb54442d18|f3fe4fc441fa6d6d6',
    'tanh|f401921fb54442d18|f3feffff15f81f9ab',
    'tanh|f402921fb54442d18|f3feffffffffca835',
    'tanh|fc00921fb54442d18|fbfefe175fa292810',
    'tanh|f4005bf0a8b145769|f3fefb8f76b1e2ab6',
    'tanh|f40862e42fefa39ef|f3ff0000000000000',
    'tanh|f40862e42fefa39f0|f3ff0000000000000',
    'tanh|f408633ce8fb9f87d|f3ff0000000000000',
    'tanh|f408633ce8fb9f87e|f3ff0000000000000',
    'tanh|fc087490a3d70a3d7|fbff0000000000000',
    'tanh|fc08749999999999a|fbff0000000000000',
    'tanh|f408fffffcb923a2a|f3ff0000000000000',
    'tanh|f4090000000000000|f3ff0000000000000',
    'tanh|fc090c80000000000|fbff0000000000000',
    'tanh|fc090cb999999999a|fbff0000000000000',
    'tanh|fc090cc0000000000|fbff0000000000000',
    'tanh|fc090cc6666666666|fbff0000000000000',
    'tanh|f3fefffffffffffff|f3fe85efab514f394',
    'tanh|f3ff0000000000001|f3fe85efab514f395',
    'tanh|fbfefffffffffffff|fbfe85efab514f394',
    'tanh|f3feb000000000000|f3fe602609aae7c23',
    'tanh|f3fd0000000000000|f3fcf597ea69a1c86',
    'tanh|f3ff4000000000000|f3feb2523bb6b2dee',
    'tanh|f4006db6db6db6db7|f3fefca228c777e6d',
    'tanh|f4018000000000000|f3fefffe63abe253c',
    'tanh|f403c000000000000|f3ff0000000000000',
    'tanh|f403a800000000000|f3ff0000000000000',
    'tanh|f403b333333333333|f3ff0000000000000',
    'tanh|f4037000000000000|f3ff0000000000000',
    'tanh|f4038000000000000|f3ff0000000000000',
    'tanh|f4065600000000000|f3ff0000000000000',
    'tanh|f406573fae561f647|f3ff0000000000000',
    'tanh|f406573fae561f651|f3ff0000000000000',
    'tanh|f4065800000000000|f3ff0000000000000',
    'tanh|f4069000000000000|f3ff0000000000000',
    'tanh|f4069100000000000|f3ff0000000000000',
    'tanh|fc069100000000000|fbff0000000000000',
    'tanh|fc069300000000000|fbff0000000000000',
    'tanh|fc065500000000000|fbff0000000000000',
    'tanh|fc066880000000000|fbff0000000000000',
    'tanh|f0003986b3c0cf469|f0003986b3c0cf469',
    'tanh|f00045080ae75f218|f00045080ae75f218',
    'tanh|f8003986b3c0cf469|f8003986b3c0cf469',
    'tanh|f4340000000000000|f3ff0000000000000',
    'tanh|fc3e0000000000000|fbff0000000000000',
    'tanh|f43e0000000000000|f3ff0000000000000',
    'tanh|f3fe6a0902de00d1b|f3fe37bbdaf8eb25d',
    'tanh|f433fffffffffffff|f3ff0000000000000',
    'tanh|f4330000000000002|f3ff0000000000000',
    'tanh|fc1e65a0bc0000000|fbff0000000000000',
    'tanh|f403daabbd85c5998|f3ff0000000000000',
    'tanh|fc013d98c72858388|fbfefff32bcd068d2',
    'tanh|f4040887afd9eca42|f3ff0000000000000',
    'tanh|f4042173b997c6c72|f3ff0000000000000',
    'tanh|fc001a826e24e3360|fbfef3c0edea810ca',
    'tanh|f403f87fdb2d1c5f0|f3ff0000000000000',
    'tanh|f40384265c3e8a490|f3ff0000000000000',
    'tanh|fc03c8b8f429ba22a|fbff0000000000000',
    'tanh|f401635e8942a8918|f3fefffc0f31f4b88',
    'tanh|fc034bbc430a2b7c4|fbff0000000000000',
    'tanh|fc02db75d79b4180a|fbfeffffffffff741',
    'tanh|fc02b67f255e2b30c|fbfefffffffffa7e1',
    'tanh|fc03e0bd7b38ed07a|fbff0000000000000',
    'tanh|fc03860227b3704b6|fbff0000000000000',
    'tanh|f4034fafc65e8193e|f3ff0000000000000',
    'tanh|f40289ee031ba2c60|f3feffffffffa6bd0',
    'tanh|fc041252a509b6b0c|fbff0000000000000',
    'tanh|fc02e85b2d6a1926c|fbfeffffffffffc18',
    'tanh|f40420f966c173f7a|f3ff0000000000000',
    'tanh|fc02d4b87009d4d4c|fbfeffffffffff2ac',
    'tanh|f403b7ae6ab13e920|f3ff0000000000000',
    'tanh|fc04317855d213bde|fbff0000000000000',
    'tanh|fc043e85366eb5cd2|fbff0000000000000',
    'tanh|fc03df51ddaa16df4|fbff0000000000000',
    'tanh|fc028332cb9f01484|fbfeffffffff780d1',
    'tanh|f3fc31bf4e0d1a470|f3fc2f7ef25e884cc',
    'tanh|fbfe4707c2c3c4b90|fbfe20c9302d1c131',
    'tanh|fbfe15439c5d23b98|fbfdfa017fe2cc77d',
    'tanh|f3faed53b7af2e560|f3faecbb45b09de99',
    'tanh|f3fd5b18b7af8e7a8|f3fd4e631ad329670',
    'tanh|fbfe8c89aff7f6a56|fbfe4c8f665afe31f',
    'tanh|fbfd8a37ecd6f616c|fbfd77d507c90cfc7',
    'tanh|f3fcc6be7ad8eae08|f3fcbf6a463906d41',
    'tanh|f3fb929f4df7431a0|f3fb91549e1b67c30',
    'tanh|fbfc7e24c05cb44e8|fbfc79c4f89e7f9ef',
    'tanh|f3fd77dea99d3436c|f3fd67da0d4f225dd',
    'tanh|fbfe5f25d52f616ec|fbfe30cb295ab6077',
    'tanh|fbfe33c43a708e90e|fbfe135f4c64e72ba',
    'tanh|f3fd1da27db525afc|f3fd167337d5b155a',
    'tanh|f3fd7c2ed7f097250|f3fd6ba06fc3ea3e9',
    'tanh|fbfc41f0ed3a4f648|fbfc3f50b2b6aea97',
    'tanh|f3fe89630fed77206|f3fe4abb379ba0f9a',
    'tanh|fbfc868ec9eefe588|fbfc81e4217c81f52',
    'tanh|fbfec54f9bbb6d3c2|fbfe6b0f43a650e30',
    'tanh|fbfc952713eb12118|fbfc8ff2e02bf1f2b',
    'tanh|fbfe6a880a548a1f6|fbfe380bbf3f925e7',
    'tanh|f3fe837e2c4688e26|f3fe4745627c95d75',
    'tanh|fbfe92536bda9d812|fbfe4fe1b9258d50a',
    'tanh|fbfc96330011034c8|fbfc90f48df8af518',
    'tanh|fbfd647f4ff3f88a0|fbfd56c2962af040a',
    'tanh|f3f472f58bc8eb648|f3f472f587ba58b3b',
    'tanh|fbd09b527b38a03df|fbd09b527b38a03df',
    'tanh|fbc8db3b0b459df96|fbc8db3b0b459df96',
    'tanh|fbf158325a8c8e121|fbf158325a7f9797d',
    'tanh|f3c5a31936db910f2|f3c5a31936db910f2',
    'tanh|fbb93d7d0e0d56981|fbb93d7d0e0d56981',
    'tanh|fbf1190ec78ad5fff|fbf1190ec783c7381',
    'tanh|fbba646ca84eca7fb|fbba646ca84eca7fb',
    'tanh|fbc5715ad9a111089|fbc5715ad9a111089',
    'tanh|fbc29b81688e196e3|fbc29b81688e196e3',
    'tanh|f3f3de8e65590af17|f3f3de8e632b9a70b',
    'tanh|fbb80eee083bc21b5|fbb80eee083bc21b5',
    'tanh|f3b83c127aa023654|f3b83c127aa023654',
    'tanh|f3d322c02f1152e3a|f3d322c02f1152e3b',
    'tanh|f3a3eb760a62b3f71|f3a3eb760a62b3f71',
    'tanh|fbc15236c86bb0b06|fbc15236c86bb0b06',
    'tanh|fbd7316cf22bcb6ea|fbd7316cf22bcb6eb',
    'tanh|f3bf5eca0bd0df288|f3bf5eca0bd0df288',
    'tanh|f39a90125011d3558|f39a90125011d3558',
    'tanh|f3cd04b4f7d30a67a|f3cd04b4f7d30a67a',
    'tanh|f3f78ff4e55f705ae|f3f78ff39ff673fdc',
    'tanh|f3d5b8b7bed95df64|f3d5b8b7bed95df64',
    'tanh|f3bc3fe1d21e318e8|f3bc3fe1d21e318e8',
    'tanh|fbbafea58a666553a|fbbafea58a666553a',
    'tanh|f39fb90e644464bc8|f39fb90e644464bc8',
    'asinh|f0000000000000000|f0000000000000000',
    'asinh|f8000000000000000|f8000000000000000',
    'asinh|f7ff0000000000000|f7ff0000000000000',
    'asinh|ffff0000000000000|ffff0000000000000',
    'asinh|nan|nan',
    'asinh|f3ff0000000000000|f3fec34366179d427',
    'asinh|fbff0000000000000|fbfec34366179d427',
    'asinh|f3fe0000000000000|f3fdecc2caec5160a',
    'asinh|fbfe0000000000000|fbfdecc2caec5160a',
    'asinh|f4000000000000000|f3ff719218313d087',
    'asinh|fc000000000000000|fbff719218313d087',
    'asinh|f3ff8000000000000|f3ff31dc0090b63d9',
    'asinh|fbff8000000000000|fbff31dc0090b63d9',
    'asinh|f4008000000000000|f3ffd185b507edc0e',
    'asinh|fc008000000000000|fbffd185b507edc0e',
    'asinh|f4024000000000000|f4007fc5c506d2bdb',
    'asinh|f4059000000000000|f40153180a93d3c2a',
    'asinh|f408f400000000000|f401e67530a363e15',
    'asinh|f0000000000000001|f0000000000000001',
    'asinh|f8000000000000001|f8000000000000001',
    'asinh|f0010000000000000|f0010000000000000',
    'asinh|f8010000000000000|f8010000000000000',
    'asinh|f7fefffffffffffff|f408633ce8fb9f87d',
    'asinh|fffefffffffffffff|fc08633ce8fb9f87d',
    'asinh|f3bc79ca10c924223|f3bc79ca10c924223',
    'asinh|fbbc79ca10c924223|fbbc79ca10c924223',
    'asinh|f3e45798ee2308c3a|f3e45798ee2308c39',
    'asinh|f4480f0cf064dd592|f4049accd6e153de6',
    'asinh|fc480f0cf064dd592|fc049accd6e153de6',
    'asinh|f7e37e43c8800759c|f40859bbfd8b83e43',
    'asinh|f400921fb54442d18|f3ffdcbf69f10006d',
    'asinh|f3ff921fb54442d18|f3ff3bc04e847ec05',
    'asinh|f3fe921fb54442d18|f3fe7144779e3f0bb',
    'asinh|f401921fb54442d18|f40044c62a1e4f804',
    'asinh|f402921fb54442d18|f4009ce5672c85ff0',
    'asinh|fc00921fb54442d18|fbffdcbf69f10006d',
    'asinh|f4005bf0a8b145769|f3ffb9b2abdf5c077',
    'asinh|f40862e42fefa39ef|f401d084d162780df',
    'asinh|f40862e42fefa39f0|f401d084d162780df',
    'asinh|f408633ce8fb9f87d|f401d094cf61c34cd',
    'asinh|f408633ce8fb9f87e|f401d094cf61c34cd',
    'asinh|fc087490a3d70a3d7|fc01d3a11396e3132',
    'asinh|fc08749999999999a|fc01d3a29d98f3474',
    'asinh|f408fffffcb923a2a|f401e7f9c280a56bd',
    'asinh|f4090000000000000|f401e7f9c2e980f49',
    'asinh|fc090c80000000000|fc01eb06d7d849726',
    'asinh|fc090cb999999999a|fc01eb149126c1425',
    'asinh|fc090cc0000000000|fc01eb161756516d6',
    'asinh|fc090cc6666666666|fc01eb179d7c96fd9',
    'asinh|f3fefffffffffffff|f3fec34366179d426',
    'asinh|f3ff0000000000001|f3fec34366179d428',
    'asinh|fbfefffffffffffff|fbfec34366179d426',
    'asinh|f3feb000000000000|f3fe886e7d30ffaa2',
    'asinh|f3fd0000000000000|f3fcfacfb2399e637',
    'asinh|f3ff4000000000000|f3ff0c2f0e40d8c01',
    'asinh|f4006db6db6db6db7|f3ffc5b3e38caa72a',
    'asinh|f4018000000000000|f4003ef2a467f8864',
    'asinh|f403c000000000000|f40101a4958728adc',
    'asinh|f403a800000000000|f400fc3e2f3f57585',
    'asinh|f403b333333333333|f400ff93ed7a77b00',
    'asinh|f4037000000000000|f400ea206569307d4',
    'asinh|f4038000000000000|f400ef91ba4a5f018',
    'asinh|f4065600000000000|f401756daddf7ef04',
    'asinh|f406573fae561f647|f40175a9647f4b472',
    'asinh|f406573fae561f651|f40175a9647f4b474',
    'asinh|f4065800000000000|f40175cd361c12d5c',
    'asinh|f4069000000000000|f4017f7441ee11091',
    'asinh|f4069100000000000|f4017f9d2a79563e6',
    'asinh|fc069100000000000|fc017f9d2a79563e6',
    'asinh|fc069300000000000|fc017feead715e42c',
    'asinh|fc065500000000000|fc01753db4126b592',
    'asinh|fc066880000000000|fc0178cccb5661f5d',
    'asinh|f0003986b3c0cf469|f0003986b3c0cf469',
    'asinh|f00045080ae75f218|f00045080ae75f218',
    'asinh|f8003986b3c0cf469|f8003986b3c0cf469',
    'asinh|f4340000000000000|f4042b708872320e2',
    'asinh|fc3e0000000000000|fc0462e42fefa39ef',
    'asinh|f43e0000000000000|f40462e42fefa39ef',
    'asinh|f3fe6a0902de00d1b|f3fe51236d508a77f',
    'asinh|f433fffffffffffff|f4042b708872320e2',
    'asinh|f4330000000000002|f40425e4f7b2737fa',
    'asinh|fc1e65a0bc0000000|fc03683d8b2cea1b8',
    'asinh|fda24155f7556b898|fc072359604308e8a',
    'asinh|f51e1bc85d6caafda|f4068f75767176dc4',
    'asinh|f5fb5fba83269638f|f40761212d486eadd',
    'asinh|f4522418e6f5c6e66|f404d2d9a572ee1e8',
    'asinh|f912fbfac7f7b60f2|f912fbfac7f7b60f2',
    'asinh|f85a40e45e726a6ea|f85a40e45e726a6ea',
    'asinh|f21b6201ea11da537|f21b6201ea11da537',
    'asinh|f021c33c99993f88b|f021c33c99993f88b',
    'asinh|ffab21e3dd3279874|fc0846301ae9cabb3',
    'asinh|fc07858b0f934e9e6|fc01aa1eb282e90a2',
    'asinh|f4d10ff1b80f12bd0|f40624a102d0c9bbe',
    'asinh|f2120f51b65ce81c7|f2120f51b65ce81c7',
    'asinh|f8f10c136401853d3|f8f10c136401853d3',
    'asinh|f257126ef802cb177|f257126ef802cb177',
    'asinh|f6d6957683f17c60b|f407f9122d060b899',
    'asinh|f86674658254e5ad8|f86674658254e5ad8',
    'asinh|fdfd0cad4093c50ea|fc07623f1d4d63be5',
    'asinh|f8de4d28e9d6dba86|f8de4d28e9d6dba86',
    'asinh|f8384b653940ceb5a|f8384b653940ceb5a',
    'asinh|f7b253eee7e452b96|f40848b18c752ed2a',
    'asinh|fbb101bcd013886ca|fbb101bcd013886ca',
    'asinh|f43503027e07a1d7c|f4043114092e558d4',
    'asinh|f360750d7322b3286|f360750d7322b3286',
    'asinh|f8ff72b41c7911c51|f8ff72b41c7911c51',
    'asinh|f8151ae5e7da1bd58|f8151ae5e7da1bd58',
    'asinh|f4036a099f04e8d12|f400e809a5b36c73f',
    'asinh|f4032c7a1fa7a00cc|f400d035abe755e2e',
    'asinh|fc0284a5145975204|fc00988bd8a5ad277',
    'asinh|fc00c1b5605860040|fbfff82958e0f72b3',
    'asinh|fc01e6d5cb2b52b68|fc005cfd6028ac22e',
    'asinh|fc03b8e725c170a4a|fc01009f2012a6894',
    'asinh|fc040dbbbbc7fc0bb|fc010d86e926d2e32',
    'asinh|fc022f933fbc2d1ac|fc00791033aeabca2',
    'asinh|f400cc92eb6b0e980|f3fffe0b7eb617abd',
    'asinh|fc03d7992e0cd53d9|fc0104ed2375bbab8',
    'asinh|fc042c7801fa32f0f|fc01146e35b3e4d15',
    'asinh|f4007fced53d7de80|f3ffd1669aac44c35',
    'asinh|f3ff275497bf70900|f3fef8ce4bbf202ab',
    'asinh|fbfbe273fe933b000|fbfbe1582db9ecb24',
    'asinh|fc01cf41f60d22cb0|fc0056b1481440765',
    'asinh|f4031f68bc42c0a60|f400ca86cf329c2a2',
    'asinh|fc0413ef1cde668bf|fc010efb2060e0331',
    'asinh|f40400201eac41b20|f4010a3729bd586ea',
    'asinh|f403ffb81b214a6a4|f4010a262775f65b1',
    'asinh|fc0290226b2df6f26|fc009c43674c7a49b',
    'asinh|fc018f25179c301e0|fc0043d5903c9dde1',
    'asinh|f40409759b8bf4152|f4010c81581a43f78',
    'asinh|fc026aa26f4ae1416|fc008fb6332b6afe5',
    'asinh|fc0416540677f1b25|fc010f889ceb354fa',
    'asinh|f403b4f77ab588bd0|f401000c4bd507afa',
    'asinh|fbe18b739a22174af|fbe18b739a22174af',
    'asinh|fbe6f4cce9dc022a7|fbe6f4cce9dc022a2',
    'asinh|f3b0160095893118f|f3b0160095893118f',
    'asinh|fbf83cd60daccd720|fbf83cd4ca25181f3',
    'asinh|fba68378fe774da02|fba68378fe774da02',
    'asinh|f3bb8be373e5fe0d1|f3bb8be373e5fe0d1',
    'asinh|f3a04355792ff6487|f3a04355792ff6487',
    'asinh|f3ad08d7d229a3080|f3ad08d7d229a3080',
    'asinh|f3abd5c3d675e8df8|f3abd5c3d675e8df8',
    'asinh|fbaf1fae4d9b9019f|fbaf1fae4d9b9019f',
    'asinh|f3e4520b834bb3be3|f3e4520b834bb3be3',
    'asinh|fbb2426fbe47be7c1|fbb2426fbe47be7c1',
    'asinh|f3d70f87b2fa59f60|f3d70f87b2fa59f60',
    'asinh|fbdc649e5e65352ea|fbdc649e5e65352ea',
    'asinh|fbe05b279af895172|fbe05b279af895172',
    'asinh|f39d30d0eed360695|f39d30d0eed360695',
    'asinh|fbef6b423a6ac807d|fbef6b423a6a4e208',
    'asinh|f3b889a02f8ca83b3|f3b889a02f8ca83b3',
    'asinh|fbad5a9fa8ced5a80|fbad5a9fa8ced5a80',
    'asinh|f3bb896f292b76448|f3bb896f292b76448',
    'asinh|f3f2f8665324f0ce6|f3f2f86652d359f10',
    'asinh|f3e3cd133c0f34eac|f3e3cd133c0f34eac',
    'asinh|fbe61f9abe8b34e91|fbe61f9abe8b34e90',
    'asinh|f3aac276efdc93e6f|f3aac276efdc93e6f',
    'asinh|f3e112ba38b9d1d2d|f3e112ba38b9d1d2d',
    'acosh|f0000000000000000|!ValueError:math domain error',
    'acosh|f8000000000000000|!ValueError:math domain error',
    'acosh|f7ff0000000000000|f7ff0000000000000',
    'acosh|ffff0000000000000|!ValueError:math domain error',
    'acosh|nan|nan',
    'acosh|f3ff0000000000000|f0000000000000000',
    'acosh|fbff0000000000000|!ValueError:math domain error',
    'acosh|f3fe0000000000000|!ValueError:math domain error',
    'acosh|fbfe0000000000000|!ValueError:math domain error',
    'acosh|f4000000000000000|f3ff5124271980434',
    'acosh|fc000000000000000|!ValueError:math domain error',
    'acosh|f3ff8000000000000|f3feecc2caec5160a',
    'acosh|fbff8000000000000|!ValueError:math domain error',
    'acosh|f4008000000000000|f3ffc34366179d427',
    'acosh|fc008000000000000|!ValueError:math domain error',
    'acosh|f4024000000000000|f4007f21ed1ce05d4',
    'acosh|f4059000000000000|f401531738dcbc626',
    'acosh|f408f400000000000|f401e6752e8a84ed4',
    'acosh|f0000000000000001|!ValueError:math domain error',
    'acosh|f8000000000000001|!ValueError:math domain error',
    'acosh|f0010000000000000|!ValueError:math domain error',
    'acosh|f8010000000000000|!ValueError:math domain error',
    'acosh|f7fefffffffffffff|f408633ce8fb9f87d',
    'acosh|fffefffffffffffff|!ValueError:math domain error',
    'acosh|f3bc79ca10c924223|!ValueError:math domain error',
    'acosh|fbbc79ca10c924223|!ValueError:math domain error',
    'acosh|f3e45798ee2308c3a|!ValueError:math domain error',
    'acosh|f4480f0cf064dd592|f4049accd6e153de6',
    'acosh|fc480f0cf064dd592|!ValueError:math domain error',
    'acosh|f7e37e43c8800759c|f40859bbfd8b83e43',
    'acosh|f400921fb54442d18|f3ffcfc02f90106c1',
    'acosh|f3ff921fb54442d18|f3ff05f23c6cbaf31',
    'acosh|f3fe921fb54442d18|!ValueError:math domain error',
    'acosh|f401921fb54442d18|f400432718f372526',
    'acosh|f402921fb54442d18|f4009c7da6362eaa7',
    'acosh|fc00921fb54442d18|!ValueError:math domain error',
    'acosh|f4005bf0a8b145769|f3ffa84eef63326e7',
    'acosh|f40862e42fefa39ef|f401d084cd38cedc0',
    'acosh|f40862e42fefa39f0|f401d084cd38cedc0',
    'acosh|f408633ce8fb9f87d|f401d094cb3a2e27f',
    'acosh|f408633ce8fb9f87e|f401d094cb3a2e27f',
    'acosh|fc087490a3d70a3d7|!ValueError:math domain error',
    'acosh|fc08749999999999a|!ValueError:math domain error',
    'acosh|f408fffffcb923a2a|f401e7f9c080a5654',
    'acosh|f4090000000000000|f401e7f9c0e980f49',
    'acosh|fc090c80000000000|!ValueError:math domain error',
    'acosh|fc090cb999999999a|!ValueError:math domain error',
    'acosh|fc090cc0000000000|!ValueError:math domain error',
    'acosh|fc090cc6666666666|!ValueError:math domain error',
    'acosh|f3fefffffffffffff|!ValueError:math domain error',
    'acosh|f3ff0000000000001|f3e56a09e667f3bcd',
    'acosh|fbfefffffffffffff|!ValueError:math domain error',
    'acosh|f3feb000000000000|!ValueError:math domain error',
    'acosh|f3fd0000000000000|!ValueError:math domain error',
    'acosh|f3ff4000000000000|f3fe62e42fefa39ef',
    'acosh|f4006db6db6db6db7|f3ffb5f92b7a888f7',
    'acosh|f4018000000000000|f4003d2b7539dba4c',
    'acosh|f403c000000000000|f401019a229699ab2',
    'acosh|f403a800000000000|f400fc26da9474329',
    'acosh|f403b333333333333|f400ff7dc845a6f43',
    'acosh|f4037000000000000|f400ea016ca9fa1c2',
    'acosh|f4038000000000000|f400ef75488216e64',
    'acosh|f4065600000000000|f401756d66274913e',
    'acosh|f406573fae561f647|f40175a91d4c6e5f9',
    'acosh|f406573fae561f651|f40175a91d4c6e5fb',
    'acosh|f4065800000000000|f40175ccef38bbbf3',
    'acosh|f4069000000000000|f4017f740d804b32c',
    'acosh|f4069100000000000|f4017f9cf64e6c10b',
    'acosh|fc069100000000000|!ValueError:math domain error',
    'acosh|fc069300000000000|!ValueError:math domain error',
    'acosh|fc065500000000000|!ValueError:math domain error',
    'acosh|fc066880000000000|!ValueError:math domain error',
    'acosh|f0003986b3c0cf469|!ValueError:math domain error',
    'acosh|f00045080ae75f218|!ValueError:math domain error',
    'acosh|f8003986b3c0cf469|!ValueError:math domain error',
    'acosh|f4340000000000000|f4042b708872320e2',
    'acosh|fc3e0000000000000|!ValueError:math domain error',
    'acosh|f43e0000000000000|f40462e42fefa39ef',
    'acosh|f3fe6a0902de00d1b|!ValueError:math domain error',
    'acosh|f433fffffffffffff|f4042b708872320e2',
    'acosh|f4330000000000002|f40425e4f7b2737fa',
    'acosh|fc1e65a0bc0000000|!ValueError:math domain error',
    'acosh|f5760d9bbba3ca146|f40704acd57fa0e02',
    'acosh|f059305fa939bb410|!ValueError:math domain error',
    'acosh|f744c3908b5dff63f|f40822b6626a0ce94',
    'acosh|f64d46ab0a6433dba|f40799e4ccdded12b',
    'acosh|f4660ccaadba3dcca|f405208b54ea51b09',
    'acosh|f452b8c3d44639c49|f404d6243e939c9b2',
    'acosh|f43978a46de311c9a|f4044a41217b7eb24',
    'acosh|f427cc4917d871e4f|f403d0175d06c3b38',
    'acosh|f4594c9b4a205b2b2|f404fab495d38ef39',
    'acosh|f5df40e32d6662e54|f4074da13475b7588',
    'acosh|f1d72ed1f0c1b532e|!ValueError:math domain error',
    'acosh|f6f3db80ea3e6784b|f40806aa72486e14d',
    'acosh|f33ebede0d84409c4|!ValueError:math domain error',
    'acosh|f00b44381d36613ac|!ValueError:math domain error',
    'acosh|f3f3de28a92f7aa61|!ValueError:math domain error',
    'acosh|f4152a4be1d7b38fe|f403018654731ab76',
    'acosh|f1301af57b61522b6|!ValueError:math domain error',
    'acosh|f6c32ea86874dd3d8|f407eb9bd8c708fb1',
    'acosh|f7cf8452693b61d5a|f40852cf8bc29fb1d',
    'acosh|f39f1dab92337e267|!ValueError:math domain error',
    'acosh|f1d0f63176f21a76c|!ValueError:math domain error',
    'acosh|f3e00ad332b3c6c9c|!ValueError:math domain error',
    'acosh|f3947f4455a5f9c3e|!ValueError:math domain error',
    'acosh|f59362eedf2baa83e|f407190d25ed87918',
    'acosh|f78be9fc290b907ef|f4083b5c287372978',
    'acosh|f40191f48f1a9cab6|f40043192eaf984f6',
    'acosh|f403a1bc36e13f180|f400fa3eba0c67d98',
    'acosh|f4034aa7c6f62f41b|f400dc4b5796fc811',
    'acosh|f403a303077cf6de0|f400faa2c9b7ed3f7',
    'acosh|f403ef81d1955bdc5|f401080e68676bd26',
    'acosh|f40402b7c03596394|f4010ad43e57e0d8e',
    'acosh|f4037f51ab10fe28f|f400ef3b12069728a',
    'acosh|f402236158be3c5eb|f4007312ced81c16b',
    'acosh|f40428671d114bc9b|f401138918f5a2bcb',
    'acosh|f403d567627dd690e|f40104973f1622099',
    'acosh|f4035ae34634cbf87|f400e26f7e702811b',
    'acosh|f403f46f72a5786da|f40108b0a3ad866e7',
    'acosh|f4028b80ef8ada319|f4009a5befd0ef58b',
    'acosh|f4032612bb2a9250b|f400cd44472d25b34',
    'acosh|f402199f15824b24a|f4006eaf84deb6830',
    'acosh|f40405e84faa6851e|f4010b9d19589548e',
    'acosh|f4042a0510fdf43fe|f40113e244c0fd397',
    'acosh|f40379a8d2a7480f6|f400ed5339ab17f75',
    'acosh|f4037b7e5c6c95de6|f400edf21f5a33a15',
    'acosh|f40381f9afb019a7e|f400f01d8f0382691',
    'acosh|f40325de8ba109373|f400cd2d85933130a',
    'acosh|f40256828e0a969b6|f40087dff9d204239',
    'acosh|f40374e51882df204|f400ebb2d0a3ec818',
    'acosh|f4040ed19a52a7521|f4010dc1881808e47',
    'acosh|f403fd21f87519ebf|f40109cb150a8f814',
    'acosh|f3feffffffffffb87|!ValueError:math domain error',
    'acosh|f3ff016003c18f95b|f3fba858d68391bd1',
    'acosh|f3fefffffff82e404|!ValueError:math domain error',
    'acosh|f3feffffdf2fbed3f|!ValueError:math domain error',
    'acosh|f3ff0000000ecdf08|f3f15c3ffffe525cd',
    'acosh|f3fefffffffff5cb2|!ValueError:math domain error',
    'acosh|f3fefffffd36f4262|!ValueError:math domain error',
    'acosh|f3ff0000a4b7c5ce1|f3f72267d4d1bfcf7',
    'acosh|f3ff00000dfe76795|f3f5529560eaa4822',
    'acosh|f3feffffffb076d01|!ValueError:math domain error',
    'acosh|f3feffffffffff643|!ValueError:math domain error',
    'acosh|f3fefffffffc0b993|!ValueError:math domain error',
    'acosh|f3ff0000000000946|f3eb139f78651bc64',
    'acosh|f3fefffffff7edb29|!ValueError:math domain error',
    'acosh|f3fefff76f75cfb17|!ValueError:math domain error',
    'acosh|f3ff0ee24d57dbf3b|f3fd5b83a497c925d',
    'acosh|f3ff00000fb32af82|f3f566a08571d1071',
    'acosh|f3fefffffc812edf9|!ValueError:math domain error',
    'acosh|f3ff00000002c6ab1|f3f02d9adc6a11f2a',
    'acosh|f3ff00024c17e2a23|f3f8125d22f77ecc3',
    'acosh|f3ff0000a3ffc6b9b|f3f721c574fbf8d8f',
    'acosh|f3ff0000000007d4c|f3ecfa909d6be3d90',
    'acosh|f3ff01e7c43a63906|f3fbf36d4ce367524',
    'acosh|f3fefffffffef285e|!ValueError:math domain error',
    'acosh|f3feee328c9ef7934|!ValueError:math domain error',
    'atanh|f0000000000000000|f0000000000000000',
    'atanh|f8000000000000000|f8000000000000000',
    'atanh|f7ff0000000000000|!ValueError:math domain error',
    'atanh|ffff0000000000000|!ValueError:math domain error',
    'atanh|nan|nan',
    'atanh|f3ff0000000000000|!ValueError:math domain error',
    'atanh|fbff0000000000000|!ValueError:math domain error',
    'atanh|f3fe0000000000000|f3fe193ea7aad030a',
    'atanh|fbfe0000000000000|fbfe193ea7aad030a',
    'atanh|f4000000000000000|!ValueError:math domain error',
    'atanh|fc000000000000000|!ValueError:math domain error',
    'atanh|f3ff8000000000000|!ValueError:math domain error',
    'atanh|fbff8000000000000|!ValueError:math domain error',
    'atanh|f4008000000000000|!ValueError:math domain error',
    'atanh|fc008000000000000|!ValueError:math domain error',
    'atanh|f4024000000000000|!ValueError:math domain error',
    'atanh|f4059000000000000|!ValueError:math domain error',
    'atanh|f408f400000000000|!ValueError:math domain error',
    'atanh|f0000000000000001|f0000000000000001',
    'atanh|f8000000000000001|f8000000000000001',
    'atanh|f0010000000000000|f0010000000000000',
    'atanh|f8010000000000000|f8010000000000000',
    'atanh|f7fefffffffffffff|!ValueError:math domain error',
    'atanh|fffefffffffffffff|!ValueError:math domain error',
    'atanh|f3bc79ca10c924223|f3bc79ca10c924223',
    'atanh|fbbc79ca10c924223|fbbc79ca10c924223',
    'atanh|f3e45798ee2308c3a|f3e45798ee2308c3b',
    'atanh|f4480f0cf064dd592|!ValueError:math domain error',
    'atanh|fc480f0cf064dd592|!ValueError:math domain error',
    'atanh|f7e37e43c8800759c|!ValueError:math domain error',
    'atanh|f400921fb54442d18|!ValueError:math domain error',
    'atanh|f3ff921fb54442d18|!ValueError:math domain error',
    'atanh|f3fe921fb54442d18|f3ff0f2eb07023069',
    'atanh|f401921fb54442d18|!ValueError:math domain error',
    'atanh|f402921fb54442d18|!ValueError:math domain error',
    'atanh|fc00921fb54442d18|!ValueError:math domain error',
    'atanh|f4005bf0a8b145769|!ValueError:math domain error',
    'atanh|f40862e42fefa39ef|!ValueError:math domain error',
    'atanh|f40862e42fefa39f0|!ValueError:math domain error',
    'atanh|f408633ce8fb9f87d|!ValueError:math domain error',
    'atanh|f408633ce8fb9f87e|!ValueError:math domain error',
    'atanh|fc087490a3d70a3d7|!ValueError:math domain error',
    'atanh|fc08749999999999a|!ValueError:math domain error',
    'atanh|f408fffffcb923a2a|!ValueError:math domain error',
    'atanh|f4090000000000000|!ValueError:math domain error',
    'atanh|fc090c80000000000|!ValueError:math domain error',
    'atanh|fc090cb999999999a|!ValueError:math domain error',
    'atanh|fc090cc0000000000|!ValueError:math domain error',
    'atanh|fc090cc6666666666|!ValueError:math domain error',
    'atanh|f3fefffffffffffff|f4032b708872320e2',
    'atanh|f3ff0000000000001|!ValueError:math domain error',
    'atanh|fbfefffffffffffff|fc032b708872320e2',
    'atanh|f3feb000000000000|f3ff3beaaf7978c58',
    'atanh|f3fd0000000000000|f3fd058aefa811452',
    'atanh|f3ff4000000000000|!ValueError:math domain error',
    'atanh|f4006db6db6db6db7|!ValueError:math domain error',
    'atanh|f4018000000000000|!ValueError:math domain error',
    'atanh|f403c000000000000|!ValueError:math domain error',
    'atanh|f403a800000000000|!ValueError:math domain error',
    'atanh|f403b333333333333|!ValueError:math domain error',
    'atanh|f4037000000000000|!ValueError:math domain error',
    'atanh|f4038000000000000|!ValueError:math domain error',
    'atanh|f4065600000000000|!ValueError:math domain error',
    'atanh|f406573fae561f647|!ValueError:math domain error',
    'atanh|f406573fae561f651|!ValueError:math domain error',
    'atanh|f4065800000000000|!ValueError:math domain error',
    'atanh|f4069000000000000|!ValueError:math domain error',
    'atanh|f4069100000000000|!ValueError:math domain error',
    'atanh|fc069100000000000|!ValueError:math domain error',
    'atanh|fc069300000000000|!ValueError:math domain error',
    'atanh|fc065500000000000|!ValueError:math domain error',
    'atanh|fc066880000000000|!ValueError:math domain error',
    'atanh|f0003986b3c0cf469|f0003986b3c0cf469',
    'atanh|f00045080ae75f218|f00045080ae75f218',
    'atanh|f8003986b3c0cf469|f8003986b3c0cf469',
    'atanh|f4340000000000000|!ValueError:math domain error',
    'atanh|fc3e0000000000000|!ValueError:math domain error',
    'atanh|f43e0000000000000|!ValueError:math domain error',
    'atanh|f3fe6a0902de00d1b|f3fec3419f04d56e7',
    'atanh|f433fffffffffffff|!ValueError:math domain error',
    'atanh|f4330000000000002|!ValueError:math domain error',
    'atanh|fc1e65a0bc0000000|!ValueError:math domain error',
    'atanh|f3fd5705926db11ec|f3fd64cac1d49b586',
    'atanh|fbfe122c689790dee|fbfe3215324408bbc',
    'atanh|f3fdca189deb98a08|f3fdecf29ddf8ad3a',
    'atanh|f3fa3221b4ec8c4e0|f3fa324637d34c7a0',
    'atanh|fbfe13ba8dc83c6b6|fbfe3444b141127b3',
    'atanh|fbfb79c5ec27e81e0|fbfb7ad98bcd3bd41',
    'atanh|f3fdc0a6e2246ca3c|f3fde133561d71f75',
    'atanh|f3fe10ff1fdcea37c|f3fe306f826bde940',
    'atanh|fbfd74012c5be6d70|fbfd85cd4ff4d5e53',
    'atanh|f3fc75744733433d0|f3fc79ad9b1496098',
    'atanh|f3fcb749b98558d98|f3fcbe37a1638ab7e',
    'atanh|f3fec63a6efd9736e|f3ff6890306387662',
    'atanh|fbfd375cc17cddc84|fbfd41873a029a7f9',
    'atanh|fbfcef90e4ac47920|fbfcf997c3de8ec5c',
    'atanh|f3fe22e371466e168|f3fe4a1fd8d32743f',
    'atanh|fbfe6f151c491c222|fbfecd7ea76b44ada',
    'atanh|fbfe62b4bef6f0832|fbfeb4e2a715c220a',
    'atanh|f3fee2afcc6335838|f3ffc31f1c40495dc',
    'atanh|fbfe63e7301d2cd2c|fbfeb731c10c786c0',
    'atanh|fbfba6ce1a7029e80|fbfba851030327704',
    'atanh|f3feed29e3d73311a|f3fffd1224c67826f',
    'atanh|fbfe98e7b0198fab2|fbff18484bf70bce9',
    'atanh|fbfc8d295f961be28|fbfc92417d744e4bc',
    'atanh|fbfc73c42f7816bc0|fbfc77eeb86c97224',
    'atanh|fbfc47bc82aef8010|fbfc4a93eaf607c68',
    'atanh|f3bb7fb87df8a38b8|f3bb7fb87df8a38b8',
    'atanh|f3eb036eefd2f7199|f3eb036eefd2f7726',
    'atanh|fbda22f1a3e05ca77|fbda22f1a3e05ca77',
    'atanh|fbfb91b485adf04ca|fbfb930023bfebcec',
    'atanh|f3ea6e5708cc0677f|f3ea6e5708cc06b67',
    'atanh|f3ed4b115f8c40f8c|f3ed4b115f8c4c81d',
    'atanh|f3f4850c5984b2652|f3f4850c5e32bb38d',
    'atanh|f3d10606afc7e2eb5|f3d10606afc7e2eb5',
    'atanh|fba2be419a1ab37cc|fba2be419a1ab37cc',
    'atanh|fbdd7c417a9c2250e|fbdd7c417a9c2250e',
    'atanh|f3bf2aaf33c46a2b7|f3bf2aaf33c46a2b7',
    'atanh|f3a8bd51825aebb60|f3a8bd51825aebb60',
    'atanh|f3a819427431e613e|f3a819427431e613e',
    'atanh|f39e29f620e0639ac|f39e29f620e0639ac',
    'atanh|fbc57e3f8c60f2e6e|fbc57e3f8c60f2e6e',
    'atanh|fb9e7666aa1500a0d|fb9e7666aa1500a0d',
    'atanh|fbd001816a2755e04|fbd001816a2755e04',
    'atanh|f3f81f9c44fd6f251|f3f81f9e290af582e',
    'atanh|fbf182f8503be92f9|fbf182f8504e54ef1',
    'atanh|f3e5b1afae978e3c0|f3e5b1afae978e3c2',
    'atanh|f3d49fef6b8c03528|f3d49fef6b8c03528',
    'atanh|f3cc4c7a614ffefb7|f3cc4c7a614ffefb7',
    'atanh|f3e7293c03eca240f|f3e7293c03eca2417',
    'atanh|f3a38376ec60023ec|f3a38376ec60023ec',
    'atanh|fba30c8999031f7b0|fba30c8999031f7b0',
    'exp|f0000000000000000|f3ff0000000000000',
    'exp|f8000000000000000|f3ff0000000000000',
    'exp|f7ff0000000000000|f7ff0000000000000',
    'exp|ffff0000000000000|f0000000000000000',
    'exp|nan|nan',
    'exp|f3ff0000000000000|f4005bf0a8b145769',
    'exp|fbff0000000000000|f3fd78b56362cef38',
    'exp|f3fe0000000000000|f3ffa61298e1e069c',
    'exp|fbfe0000000000000|f3fe368b2fc6f960a',
    'exp|f4000000000000000|f401d8e64b8d4ddae',
    'exp|fc000000000000000|f3fc152aaa3bf81cc',
    'exp|f3ff8000000000000|f4011ed3fe64fc541',
    'exp|fbff8000000000000|f3fcc8f87724b5c1d',
    'exp|f4008000000000000|f403415e5bf6fb106',
    'exp|fc008000000000000|f3fa97db0ccceb0af',
    'exp|f4024000000000000|f40d5829dcf950560',
    'exp|f4059000000000000|f48f3494a9b171bf5',
    'exp|f408f400000000000|!OverflowError:math range error',
    'exp|f0000000000000001|f3ff0000000000000',
    'exp|f8000000000000001|f3ff0000000000000',
    'exp|f0010000000000000|f3ff0000000000000',
    'exp|f8010000000000000|f3ff0000000000000',
    'exp|f7fefffffffffffff|!OverflowError:math range error',
    'exp|fffefffffffffffff|f0000000000000000',
    'exp|f3bc79ca10c924223|f3ff0000000000000',
    'exp|fbbc79ca10c924223|f3ff0000000000000',
    'exp|f3e45798ee2308c3a|f3ff0000002af31dc',
    'exp|f4480f0cf064dd592|!OverflowError:math range error',
    'exp|fc480f0cf064dd592|f0000000000000000',
    'exp|f7e37e43c8800759c|!OverflowError:math range error',
    'exp|f400921fb54442d18|f403724046eb09339',
    'exp|f3ff921fb54442d18|f40133dedc855935f',
    'exp|f3fe921fb54442d18|f40018bd669471caa',
    'exp|f401921fb54442d18|f4080bbeee9177e18',
    'exp|f402921fb54442d18|f4111807d40a6e512',
    'exp|fc00921fb54442d18|f3fa620227b598efa',
    'exp|f4005bf0a8b145769|f402e4efb75e4527a',
    'exp|f40862e42fefa39ef|f7fefffffffffff2a',
    'exp|f40862e42fefa39f0|!OverflowError:math range error',
    'exp|f408633ce8fb9f87d|!OverflowError:math range error',
    'exp|f408633ce8fb9f87e|!OverflowError:math range error',
    'exp|fc087490a3d70a3d7|f0000000000000001',
    'exp|fc08749999999999a|f0000000000000000',
    'exp|f408fffffcb923a2a|!OverflowError:math range error',
    'exp|f4090000000000000|!OverflowError:math range error',
    'exp|fc090c80000000000|f0000000000000000',
    'exp|fc090cb999999999a|f0000000000000000',
    'exp|fc090cc0000000000|f0000000000000000',
    'exp|fc090cc6666666666|f0000000000000000',
    'exp|f3fefffffffffffff|f4005bf0a8b145769',
    'exp|f3ff0000000000001|f4005bf0a8b14576b',
    'exp|fbfefffffffffffff|f3fd78b56362cef39',
    'exp|f3feb000000000000|f400299be1f3e7f1c',
    'exp|f3fd0000000000000|f3ff48b5e3c3e8186',
    'exp|f3ff4000000000000|f400bec38edb0faf0',
    'exp|f4006db6db6db6db7|f40316965b31b7de4',
    'exp|f4018000000000000|f407936dc5690c08f',
    'exp|f403c000000000000|f42750bba3796379a',
    'exp|f403a800000000000|f4252c8a86d70c9e9',
    'exp|f403b333333333333|f4262e9b954f829aa',
    'exp|f4037000000000000|f420226af33b1fdc1',
    'exp|f4038000000000000|f4218ab7fb5475fb7',
    'exp|f4065600000000000|f4f5a01e6ff52efb1',
    'exp|f406573fae561f647|f4f68476d05e4c8db',
    'exp|f406573fae561f651|f4f68476d05e4d071',
    'exp|f4065800000000000|f4f71ac8383f35fbd',
    'exp|f4069000000000000|f51f73f60ea79f5b9',
    'exp|f4069100000000000|f52032a150cbd140c',
    'exp|fc069100000000000|f2ddab75a9120ca42',
    'exp|fc069300000000000|f2dc3a81d83b44a7f',
    'exp|fc065500000000000|f30903a9ad316d390',
    'exp|fc066880000000000|f2faf001fc85b8bb5',
    'exp|f0003986b3c0cf469|f3ff0000000000000',
    'exp|f00045080ae75f218|f3ff0000000000000',
    'exp|f8003986b3c0cf469|f3ff0000000000000',
    'exp|f4340000000000000|!OverflowError:math range error',
    'exp|fc3e0000000000000|f0000000000000000',
    'exp|f43e0000000000000|!OverflowError:math range error',
    'exp|f3fe6a0902de00d1b|f4000398d2310dab5',
    'exp|f433fffffffffffff|!OverflowError:math range error',
    'exp|f4330000000000002|!OverflowError:math range error',
    'exp|fc1e65a0bc0000000|f0000000000000000',
    'exp|f4027131873d8ba30|f40f9042fc498967c',
    'exp|fc0434e8d4c9fa6aa|f3c7397aa13349559',
    'exp|fc027baeebd0a1568|f3edd7e131ff61d66',
    'exp|f4030c7adb8bed5bc|f41727c979a816b7d',
    'exp|f40437bcbfd9f0fec|f43729b41abc984e3',
    'exp|fc01cd9303b9578e8|f3f482b8117dd4966',
    'exp|f402474cb8b740934|f40db059419a6fc67',
    'exp|f402ed0de7dc724b4|f4152c08061a11233',
    'exp|f40290ddf6d55ee74|f4110d3ed616c138d',
    'exp|f403c2481a3cac030|f42784583ecd6cb1c',
    'exp|f4043e88dcace94cc|f4385c24c91ca8afc',
    'exp|f3fff83ed5dd6be80|f401caca27fd6b2f1',
    'exp|fc040a958577670ca|f3cee6156cf61cefe',
    'exp|f403f2071593ad1b0|f42bdfd461508c4f8',
    'exp|f403a0d006983abbc|f4247f91a45db2197',
    'exp|f40415ae9464027dc|f4310de7269ce0bfe',
    'exp|f4030bc40bbf87f14|f4171ae0336ab5d38',
    'exp|fc01d5ef46229cc60|f3f4535caa4f055af',
    'exp|f4023fd74a6bc8840|f40d56751dc7beb5e',
    'exp|f403923cd0eba59c8|f423348060a748a61',
    'exp|fc0433c60ff97c6f1|f3c7694cded284a05',
    'exp|fbffe95b7762d1160|f3fc2ecc60a02b3ff',
    'exp|f40129525170f7e98|f405a08619588f4b4',
    'exp|fc020f4706cabb116|f3f2b472d5f258245',
    'exp|f40410b71613e26ce|f4302223cfa24424c',
    'exp|f407da34d76350320|f6ab19287fcd8bba6',
    'exp|f4058a0d3067d4f80|f48d16fc2472ab516',
    'exp|f40749b2ac371bbf0|f5da92b4c1e63699c',
    'exp|f406cc6d2cc0602fc|f54b17a6e1b8df906',
    'exp|fc062105103df8510|f32e6e26ebab9a962',
    'exp|f40372aaecbc33840|f420571c13efb0a80',
    'exp|f4068bca02306e464|f51c6a69378955816',
    'exp|f405cbb29d63d2c48|f4a4be0040e3a4c8e',
    'exp|f40845318c523d91e|f7a93d6aca7044a4d',
    'exp|f407317cb91585f58|f5b7a71a880b1013d',
    'exp|f40816c64ff7b1806|f7234bad264777ae5',
    'exp|f407d7aef455efce4|f6a768de0a70fc51c',
    'exp|fc07fc991b3a7d55b|f121300872c3650ea',
    'exp|fc07f640497274772|f12a52eb64d006fda',
    'exp|f40710b1256511096|f58854770a50a2ab1',
    'exp|f407138eb92b8d5c8|f58c75a0ae2e1f887',
    'exp|f4085b6e43234953c|f7e9635bb59f1c11e',
    'exp|f405ccc28bc5b90b0|f4a522d3f3351224d',
    'exp|f4082c286a614f96a|f7610d33f44dbef64',
    'exp|fc07fed88bbb6f68f|f11e00ebb140a6d93',
    'exp|f4081a7125f7b5b0a|f72df0618508022a7',
    'exp|fc085304bce8a4ff4|f02cbd8643ba78793',
    'exp|f407f6e1b41725c10|f6d46b433413a49f9',
    'exp|fc0423995466a52f0|f3ca5513dd396af4c',
    'exp|f4071a2ba00e75d8c|f5960fb253e1de221',
    'exp|f3d66f2e7483e757e|f3ff0000000000b79',
    'exp|fbba00a6412594801|f3ff0000000000000',
    'exp|f3c96215083a0e3de|f3ff0000000000000',
    'exp|f39e6f86cdbb04170|f3ff0000000000000',
    'exp|fba0e6a69fc58a392|f3ff0000000000000',
    'exp|f3dc3843eb9cb934d|f3ff0000000027088',
    'exp|f3c47919ae6ef7852|f3ff0000000000000',
    'exp|f3dc5faa6581555d8|f3ff000000002bf55',
    'exp|f3d9e5d5f8d4058fe|f3ff0000000007975',
    'exp|fbc9bdf2cc8fd9ba9|f3fefffffffffffff',
    'exp|fbf1177c778b0096c|f3fefff7442f5594d',
    'exp|fbea90bdac346b8ac|f3feffffe6f425d99',
    'exp|fbf842fe41a18eb87|f3fefafa5fb4261f5',
    'exp|fbb9149405b08f9b4|f3ff0000000000000',
    'exp|fb9d92459c4b6e673|f3ff0000000000000',
    'exp|fbc65b7162b032593|f3ff0000000000000',
    'exp|fbe80a7558180d3fa|f3fefffffbd62aa3f',
    'exp|f3de3e79b797c7eb5|f3ff000000009f3ce',
    'exp|fbe067f29edf79975|f3fefffffffa60358',
    'exp|f3d267306b65ff310|f3ff00000000000b4',
    'exp|fbab66cdd59a55add|f3ff0000000000000',
    'exp|f3b84f1085b5dc4e2|f3ff0000000000000',
    'exp|fbbc4163fcb9fa358|f3ff0000000000000',
    'exp|f3da1609f368b12df|f3ff0000000008b05',
    'exp|f3c11e9ca87c7d8d1|f3ff0000000000000',
    'exp2|f0000000000000000|f3ff0000000000000',
    'exp2|f8000000000000000|f3ff0000000000000',
    'exp2|f7ff0000000000000|f7ff0000000000000',
    'exp2|ffff0000000000000|f0000000000000000',
    'exp2|nan|nan',
    'exp2|f3ff0000000000000|f4000000000000000',
    'exp2|fbff0000000000000|f3fe0000000000000',
    'exp2|f3fe0000000000000|f3ff6a09e667f3bcd',
    'exp2|fbfe0000000000000|f3fe6a09e667f3bcd',
    'exp2|f4000000000000000|f4010000000000000',
    'exp2|fc000000000000000|f3fd0000000000000',
    'exp2|f3ff8000000000000|f4006a09e667f3bcd',
    'exp2|fbff8000000000000|f3fd6a09e667f3bcd',
    'exp2|f4008000000000000|f4020000000000000',
    'exp2|fc008000000000000|f3fc0000000000000',
    'exp2|f4024000000000000|f4090000000000000',
    'exp2|f4059000000000000|f4630000000000000',
    'exp2|f408f400000000000|f7e70000000000000',
    'exp2|f0000000000000001|f3ff0000000000000',
    'exp2|f8000000000000001|f3ff0000000000000',
    'exp2|f0010000000000000|f3ff0000000000000',
    'exp2|f8010000000000000|f3ff0000000000000',
    'exp2|f7fefffffffffffff|!OverflowError:math range error',
    'exp2|fffefffffffffffff|f0000000000000000',
    'exp2|f3bc79ca10c924223|f3ff0000000000000',
    'exp2|fbbc79ca10c924223|f3ff0000000000000',
    'exp2|f3e45798ee2308c3a|f3ff0000001dc53be',
    'exp2|f4480f0cf064dd592|!OverflowError:math range error',
    'exp2|fc480f0cf064dd592|f0000000000000000',
    'exp2|f7e37e43c8800759c|!OverflowError:math range error',
    'exp2|f400921fb54442d18|f4021a6637e666f83',
    'exp2|f3ff921fb54442d18|f4007c3f73e5e9df5',
    'exp2|f3fe921fb54442d18|f3ffb93bbf8582e13',
    'exp2|f401921fb54442d18|f40537855bf832a9a',
    'exp2|f402921fb54442d18|f40b7b154aedbc073',
    'exp2|fc00921fb54442d18|f3fbd0231bd5e9cfd',
    'exp2|f4005bf0a8b145769|f401a52d3c6f8818e',
    'exp2|f40862e42fefa39ef|f6c4b869b3585f2af',
    'exp2|f40862e42fefa39f0|f6c4b869b3585f511',
    'exp2|f408633ce8fb9f87d|f6c56408001eeb77c',
    'exp2|f408633ce8fb9f87e|f6c56408001eeb96a',
    'exp2|fc087490a3d70a3d7|f115d3e1b7419544a',
    'exp2|fc08749999999999a|f115bdb8cdadbe029',
    'exp2|f408fffffcb923a2a|f7fefff6ea43bd988',
    'exp2|f4090000000000000|!OverflowError:math range error',
    'exp2|fc090c80000000000|f0000000000000001',
    'exp2|fc090cb999999999a|f0000000000000001',
    'exp2|fc090cc0000000000|f0000000000000000',
    'exp2|fc090cc6666666666|f0000000000000000',
    'exp2|f3fefffffffffffff|f3fffffffffffffff',
    'exp2|f3ff0000000000001|f4000000000000001',
    'exp2|fbfefffffffffffff|f3fe0000000000000',
    'exp2|f3feb000000000000|f3ffcb720dcef9069',
    'exp2|f3fd0000000000000|f3ff306fe0a31b715',
    'exp2|f3ff4000000000000|f400306fe0a31b715',
    'exp2|f4006db6db6db6db7|f401cfbb031a741a5',
    'exp2|f4018000000000000|f4050000000000000',
    'exp2|f403c000000000000|f41b0000000000000',
    'exp2|f403a800000000000|f4196a09e667f3bcd',
    'exp2|f403b333333333333|f41a2611186bae672',
    'exp2|f4037000000000000|f4160000000000000',
    'exp2|f4038000000000000|f4170000000000000',
    'exp2|f4065600000000000|f4aa0000000000000',
    'exp2|f406573fae561f647|f4aa8aa2b09334bf7',
    'exp2|f406573fae561f651|f4aa8aa2b0933514f',
    'exp2|f4065800000000000|f4ab0000000000000',
    'exp2|f4069000000000000|f4c70000000000000',
    'exp2|f4069100000000000|f4c76a09e667f3bcd',
    'exp2|fc069100000000000|f3366a09e667f3bcd',
    'exp2|fc069300000000000|f3356a09e667f3bcd',
    'exp2|fc065500000000000|f3546a09e667f3bcd',
    'exp2|fc066880000000000|f34aae89f995ad3ad',
    'exp2|f0003986b3c0cf469|f3ff0000000000000',
    'exp2|f00045080ae75f218|f3ff0000000000000',
    'exp2|f8003986b3c0cf469|f3ff0000000000000',
    'exp2|f4340000000000000|!OverflowError:math range error',
    'exp2|fc3e0000000000000|f0000000000000000',
    'exp2|f43e0000000000000|!OverflowError:math range error',
    'exp2|f3fe6a0902de00d1b|f3ffa1ecc8039fa8f',
    'exp2|f433fffffffffffff|!OverflowError:math range error',
    'exp2|f4330000000000002|!OverflowError:math range error',
    'exp2|fc1e65a0bc0000000|f0000000000000000',
    'exp2|fc033128d74b1dbbe|f3ebe6ea7e07c9cbc',
    'exp2|fc01ac4c22aa272f8|f3f83ce4ab391515a',
    'exp2|fc041c8b9b25543ac|f3db59548c92747f0',
    'exp2|fc0415f41ab1a279d|f3dc31aa49fdf47fb',
    'exp2|f40308f2fb3e40a1e|f40f793c49af2eab4',
    'exp2|f403e62466170ab78|f41d4e0acb849a8b0',
    'exp2|fc0394aa3b09ddacf|f3e5a2502f56e713a',
    'exp2|fc030998c527d098a|f3ee51d76a52c5530',
    'exp2|fc033661ce0628d03|f3eb8453469b57567',
    'exp2|fc0308b33cb7e9904|f3ee5f38ed31825bf',
    'exp2|fc03ac865fb41f8ea|f3e42997a7b54b426',
    'exp2|fc041c289296cbca1|f3db6519e7f2e707b',
    'exp2|f402c7732d6cbf2b4|f40d2cd4c0b89c0f0',
    'exp2|fc02ffec799c3f1ec|f3ef006c5bdd815df',
    'exp2|fc04105a7edbb9f02|f3dcf08e5863ce22e',
    'exp2|fc03b0a303a1d70d6|f3e3f211a58f8a0c2',
    'exp2|fc00a8130cf3813f0|f3fb9c1e9202c0720',
    'exp2|f402afc3ec2b74d30|f40c6833f6ce10fc6',
    'exp2|f40359b90ef159288|f41486183892153a3',
    'exp2|fc00fb09ee97623f0|f3fb06f88d79e2d6b',
    'exp2|fc035c547b11dabde|f3e92c1d9c490305d',
    'exp2|f403fa6e183010ecc|f41e923aff94924b0',
    'exp2|fc038ba11283e9caf|f3e6355df6806b746',
    'exp2|f403764e944cdd636|f416506f626a497d0',
    'exp2|f401753c90594d520|f404c7a9932fc55ad',
    'exp2|fc077bb8bed72f26f|f2833679dc05bdc73',
    'exp2|f4077686d02eabdcc|f57570c7844351500',
    'exp2|f4083125644c1420a|f6613974f81b44df7',
    'exp2|fc06b48f129ce590c|f324a5d7b73f6d7f7',
    'exp2|fc0737dcbf0ccc0c3|f2c719a3e894bdcbe',
    'exp2|f402093ebf361c900|f40738c2697912a65',
    'exp2|f406588bc6ef13780|f4ab35546f3f22aa7',
    'exp2|fc0731c39c17c4c57|f2cd2d79dcba6233c',
    'exp2|fc082d774713745d6|f1a40c61c28e5f4fe',
    'exp2|fc061f6a26cb61c24|f36f39938934e744f',
    'exp2|f4071833514e06bac|f517262911b436a11',
    'exp2|fc083413d5c15a639|f196cbdb349f5403c',
    'exp2|fc07b19894f8d4609|f24d52b9f91d3b75a',
    'exp2|fc082ea876a339fa4|f1a19b408df639af9',
    'exp2|fc077a4b9911b70a9|f284a13a9f36b148c',
    'exp2|fc0562ab896ef02d8|f3a642599069ba0d5',
    'exp2|fc067419f7c9d966c|f344ee5028dd82b6b',
    'exp2|fc070dc16fd11d6a8|f2f12f4146d3998ba',
    'exp2|fc07f4ad59cf90551|f20a4034455c1233e',
    'exp2|f40743417f6f4d174|f54231ac9533c4747',
    'exp2|fc07e913391cff65c|f215e6086371c3847',
    'exp2|fc0596f185f3b6df0|f399336f59f7eb735',
    'exp2|f40759a7082867c24|f5589265188134e34',
    'exp2|fc04b13031dd8c2f0|f3c8cde8e9957a436',
    'exp2|fc072bdaabb3344a6|f2d31b3a3dc32e80c',
    'exp2|fbd8b5610323cac6f|f3fefffffffffb435',
    'exp2|f3edb36abe34e4930|f3ff00004b73c2126',
    'exp2|fbab4e0c02e86b5c6|f3ff0000000000000',
    'exp2|f3b5bae9dd2abecff|f3ff0000000000000',
    'exp2|fbcaf58fa1d527b71|f3fefffffffffffff',
    'exp2|fbb091b1ee6c5a841|f3ff0000000000000',
    'exp2|fb9a97af76f267dcb|f3ff0000000000000',
    'exp2|fbaacadc0ada5ccb7|f3ff0000000000000',
    'exp2|fbe09c9e1ddb73e86|f3fefffffffb87fb2',
    'exp2|fbcc6aa614fc07ec7|f3feffffffffffffc',
    'exp2|f3b918ed08c85b61a|f3ff0000000000000',
    'exp2|fbed5a880970aab83|f3feffff87e6ce4f8',
    'exp2|f3e98abf9717ff05e|f3ff0000044679a02',
    'exp2|f3dff8307b66f2baa|f3ff000000015d7a4',
    'exp2|fbcd6c114c87d21a6|f3feffffffffffff8',
    'exp2|f3af444b18aea2bac|f3ff0000000000000',
    'exp2|f3bf07f51f7bb3bde|f3ff0000000000000',
    'exp2|f3b7e79e4b5a4b91b|f3ff0000000000000',
    'exp2|fba77b85866ad60fd|f3ff0000000000000',
    'exp2|fbf83791a44d8a0f4|f3fefca2fcec94a50',
    'exp2|f3cb7ff742b094461|f3ff0000000000001',
    'exp2|f3a8ac4c40fde0e2e|f3ff0000000000000',
    'exp2|f3a47037e45af8bea|f3ff0000000000000',
    'exp2|f3e3beccd65c5d3fa|f3ff000000135b2c1',
    'exp2|fba48d064b49eceac|f3ff0000000000000',
    'expm1|f0000000000000000|f0000000000000000',
    'expm1|f8000000000000000|f8000000000000000',
    'expm1|f7ff0000000000000|f7ff0000000000000',
    'expm1|ffff0000000000000|fbff0000000000000',
    'expm1|nan|nan',
    'expm1|f3ff0000000000000|f3ffb7e151628aed2',
    'expm1|fbff0000000000000|fbfe43a54e4e98864',
    'expm1|f3fe0000000000000|f3fe4c2531c3c0d38',
    'expm1|fbfe0000000000000|fbfd92e9a0720d3ec',
    'expm1|f4000000000000000|f40198e64b8d4ddae',
    'expm1|fc000000000000000|fbfebab5557101f8d',
    'expm1|f3ff8000000000000|f400bda7fcc9f8a83',
    'expm1|fbff8000000000000|fbfe8dc1e236d28f9',
    'expm1|f4008000000000000|f403315e5bf6fb106',
    'expm1|fc008000000000000|fbfee6824f33314f5',
    'expm1|f4024000000000000|f40d5825dcf950560',
    'expm1|f4059000000000000|f48f3494a9b171bf5',
    'expm1|f408f400000000000|!OverflowError:math range error',
    'expm1|f0000000000000001|f0000000000000001',
    'expm1|f8000000000000001|f8000000000000001',
    'expm1|f0010000000000000|f0010000000000000',
    'expm1|f8010000000000000|f8010000000000000',
    'expm1|f7fefffffffffffff|!OverflowError:math range error',
    'expm1|fffefffffffffffff|fbff0000000000000',
    'expm1|f3bc79ca10c924223|f3bc79ca10c924223',
    'expm1|fbbc79ca10c924223|fbbc79ca10c924223',
    'expm1|f3e45798ee2308c3a|f3e45798ee3fdb764',
    'expm1|f4480f0cf064dd592|!OverflowError:math range error',
    'expm1|fc480f0cf064dd592|fbff0000000000000',
    'expm1|f7e37e43c8800759c|!OverflowError:math range error',
    'expm1|f400921fb54442d18|f403624046eb09339',
    'expm1|f3ff921fb54442d18|f400e7bdb90ab26be',
    'expm1|f3fe921fb54442d18|f3ff317acd28e3955',
    'expm1|f401921fb54442d18|f4080b3eee9177e18',
    'expm1|f402921fb54442d18|f4111807940a6e512',
    'expm1|fc00921fb54442d18|fbfee9dfdd84a6710',
    'expm1|f4005bf0a8b145769|f402c4efb75e4527a',
    'expm1|f40862e42fefa39ef|f7fefffffffffff2a',
    'expm1|f40862e42fefa39f0|!OverflowError:math range error',
    'expm1|f408633ce8fb9f87d|!OverflowError:math range error',
    'expm1|f408633ce8fb9f87e|!OverflowError:math range error',
    'expm1|fc087490a3d70a3d7|fbff0000000000000',
    'expm1|fc08749999999999a|fbff0000000000000',
    'expm1|f408fffffcb923a2a|!OverflowError:math range error',
    'expm1|f4090000000000000|!OverflowError:math range error',
    'expm1|fc090c80000000000|fbff0000000000000',
    'expm1|fc090cb999999999a|fbff0000000000000',
    'expm1|fc090cc0000000000|fbff0000000000000',
    'expm1|fc090cc6666666666|fbff0000000000000',
    'expm1|f3fefffffffffffff|f3ffb7e151628aed1',
    'expm1|f3ff0000000000001|f3ffb7e151628aed6',
    'expm1|fbfefffffffffffff|fbfe43a54e4e98864',
    'expm1|f3feb000000000000|f3ff5337c3e7cfe38',
    'expm1|f3fd0000000000000|f3fd22d78f0fa061a',
    'expm1|f3ff4000000000000|f4003ec38edb0faf0',
    'expm1|f4006db6db6db6db7|f40306965b31b7de4',
    'expm1|f4018000000000000|f407926dc5690c08f',
    'expm1|f403c000000000000|f42750bba3796279a',
    'expm1|f403a800000000000|f4252c8a86d7089e9',
    'expm1|f403b333333333333|f4262e9b954f809aa',
    'expm1|f4037000000000000|f420226af33a9fdc1',
    'expm1|f4038000000000000|f4218ab7fb5435fb7',
    'expm1|f4065600000000000|f4f5a01e6ff52efb1',
    'expm1|f406573fae561f647|f4f68476d05e4c8db',
    'expm1|f406573fae561f651|f4f68476d05e4d072',
    'expm1|f4065800000000000|f4f71ac8383f35fbd',
    'expm1|f4069000000000000|f51f73f60ea79f5b9',
    'expm1|f4069100000000000|f52032a150cbd140c',
    'expm1|fc069100000000000|fbff0000000000000',
    'expm1|fc069300000000000|fbff0000000000000',
    'expm1|fc065500000000000|fbff0000000000000',
    'expm1|fc066880000000000|fbff0000000000000',
    'expm1|f0003986b3c0cf469|f0003986b3c0cf469',
    'expm1|f00045080ae75f218|f00045080ae75f218',
    'expm1|f8003986b3c0cf469|f8003986b3c0cf469',
    'expm1|f4340000000000000|!OverflowError:math range error',
    'expm1|fc3e0000000000000|fbff0000000000000',
    'expm1|f43e0000000000000|!OverflowError:math range error',
    'expm1|f3fe6a0902de00d1b|f3ff0731a4621b56a',
    'expm1|f433fffffffffffff|!OverflowError:math range error',
    'expm1|f4330000000000002|!OverflowError:math range error',
    'expm1|fc1e65a0bc0000000|fbff0000000000000',
    'expm1|f4024810320e1658c|f40dbac60be59e891',
    'expm1|f402e105d3ec60924|f4149c0293241b84a',
    'expm1|fc00ed60cb53fb9e0|fbfef527641edca63',
    'expm1|f4031302d631718d6|f417bce50b298e54b',
    'expm1|f402087e853514e7c|f40ae5c666398b674',
    'expm1|f4014743fce4469c8|f4064a82b8a92652a',
    'expm1|f403d7712c756ac54|f4296c5aa531296d4',
    'expm1|fc02cceb5e1f68fc8|fbfeffffed5de2bac',
    'expm1|fc016f3161ba2c140|fbfefe5988435a85b',
    'expm1|f40361a319f179e7c|f41ed965a6740e990',
    'expm1|f403dc0af6ab2ca58|f429e5bd510b2441a',
    'expm1|fc03f2372cfdc3163|fbfeffffffffffef2',
    'expm1|fc022a4734cbd6f58|fbfefff444a38730d',
    'expm1|fc0267e0b714c2f10|fbfefffe49e0a65a5',
    'expm1|fc00e74fc1c095ff0|fbfef4a0a02114f3e',
    'expm1|f404390a781a08082|f4375e63e042de7d8',
    'expm1|f403ea5bd86886ad4|f42b291dd9fe0a5e5',
    'expm1|fc0387c8b3037150c|fbfeffffffffccf6c',
    'expm1|f403142faab959d6e|f417deccbe0d2febf',
    'expm1|fc042f3e0c26ba690|fbff0000000000000',
    'expm1|fc038ac5f2c4bc1b8|fbfeffffffffd5a94',
    'expm1|fc042c5f7b48cfe28|fbff0000000000000',
    'expm1|f4027557559b57a08|f40fc7a664e3832ab',
    'expm1|fc02084227ada47ec|fbfeffde0820398ca',
    'expm1|f40216f2c56167168|f40b7d9a8c42e3f59',
    'expm1|fc052fa9d96d78a68|fbff0000000000000',
    'expm1|fc073a7bcb418800d|fbff0000000000000',
    'expm1|f407194d23870ea78|f594c7b9f6b8c3b80',
    'expm1|fc07559801603d4b0|fbff0000000000000',
    'expm1|fc067f550e4187be4|fbff0000000000000',
    'expm1|f40753e78857c549c|f5e94cc7cf93ff00f',
    'expm1|f406f516041077678|f5685f712e84008b0',
    'expm1|fc05d58c95f89ff80|fbff0000000000000',
    'expm1|fc05ecf1265591608|fbff0000000000000',
    'expm1|fc07f7907f547d7e8|fbff0000000000000',
    'expm1|fc085cc737360579f|fbff0000000000000',
    'expm1|fc06a47d4272f6c7c|fbff0000000000000',
    'expm1|f407548803db5e9d0|f5ea3771c0533cefa',
    'expm1|fc02e8e030e66d8c0|fbfefffff838ce420',
    'expm1|fc07c39c2eb0ead87|fbff0000000000000',
    'expm1|f40846995247f8140|f7ad49c1dd4c8b8a8',
    'expm1|f40738a7505ac72a0|f5c20b911329021cd',
    'expm1|fc070ace712494e86|fbff0000000000000',
    'expm1|f40209a47d2948a00|f40af7872f5f527db',
    'expm1|fc074f97728cbd7f8|fbff0000000000000',
    'expm1|f40749c89ef6a1884|f5dab6c16737bf8d0',
    'expm1|fc0405661f1cd3ab0|fbfefffffffffffc6',
    'expm1|fc07c318234afe7c8|fbff0000000000000',
    'expm1|fc076051eba499bc8|fbff0000000000000',
    'expm1|f4066f31c93d46a2c|f507d573032ff124d',
    'expm1|f3c9cab20dfad48a5|f3c9cab20dfad48a5',
    'expm1|f3f03bba75495319d|f3f03bbbfaaef7b52',
    'expm1|fbdfe4eeacc02ef9f|fbdfe4eeacbe63ae4',
    'expm1|fbe024d815176ee30|fbe024d815161fe56',
    'expm1|fbcd19944758c2ff7|fbcd19944758c2ff5',
    'expm1|fbea9844e99636930|fbea9844df69c7d1d',
    'expm1|f3fb2aaf82ad782bf|f3fb35d8705656065',
    'expm1|f3e3f8d3e62a52973|f3e3f8d3e6496eaf8',
    'expm1|fbf4fe2ad3266a0f2|fbf4fdeb4d8247dea',
    'expm1|f3bf285dcc8657952|f3bf285dcc8657952',
    'expm1|f3fb3a00551e1f0b5|f3fb4659bfe03568a',
    'expm1|fbee0e9af3c9bfbf5|fbee0e9aac46fe569',
    'expm1|fbab9331f9d288e33|fbab9331f9d288e33',
    'expm1|f3abccee06e6e81fa|f3abccee06e6e81fa',
    'expm1|f3f83474151b80d8f|f3f835e8e7e082f97',
    'expm1|fbe43f70cd730ac3a|fbe43f70cd5a211e8',
    'expm1|f39d54187135e334f|f39d54187135e334f',
    'expm1|fbba192bc6b4f6538|fbba192bc6b4f6538',
    'expm1|fbdd46a2d6107b848|fbdd46a2d610476c2',
    'expm1|fbf721dd354677d52|fbf72139588c2d8ed',
    'expm1|f3b9c423b782ea6db|f3b9c423b782ea6db',
    'expm1|fbea53c1ffcd0e8ca|fbea53c1f8c1612ba',
    'expm1|fbd4d31157c11d76c|fbd4d31157c11d418',
    'expm1|f3f7836d392c9591a|f3f78492f6fd0b5a8',
    'expm1|f3a2b56cc31333b32|f3a2b56cc31333b32',
    'expm1|f3fe09ae35759da60|f3fe5c41f0de529ad',
    'expm1|f3fed594be741d0b6|f3ff808ceac0d1677',
    'expm1|fbfd6b510f1f9f0f0|fbfd31db14dfe5344',
    'expm1|fbfeb5dd8997cb1fc|fbfe264cc0e2fa4f5',
    'expm1|fbfe694fcf177de4e|fbfe0330adfc7c8e5',
    'expm1|fbfe0d897453b2da8|fbfda31e595c05048',
    'expm1|f3feafa362df6daca|f3ff52cc22f469ea0',
    'expm1|f3fe8bbb44972e11e|f3ff2a835f35c9c1f',
    'expm1|f3fec7f2764526a8e|f3ff6fb7f02499a54',
    'expm1|f3fe3e6fa7654552a|f3feb99fee236d6b8',
    'expm1|f3fb2e74b112b6860|f3fb39e71c2783838',
    'expm1|f3f84d002d875af80|f3f84eb2cf94c3a30',
    'expm1|f3fe549db616d9946|f3fee3d7ffed8cac7',
    'expm1|f3fdd24aff7a3f0a0|f3fe274b74ce6658a',
    'expm1|f3fedeb4b9c814846|f3ff8c119a800a4ec',
    'expm1|fbfeda8520037ecb4|fbfe3557249fca7d1',
    'expm1|fbfe14fcc055a5d78|fbfdabdb54eb94d7b',
    'expm1|f3fe8f086ca4a5f96|f3ff2e19a97f7aada',
    'expm1|f3feb73224aabe1cc|f3ff5ba470dbd5a3e',
    'expm1|fbfe74bfc18299896|fbfe08c661b194399',
    'expm1|fbfe0ae41ede43004|fbfd9ffc11cf38b06',
    'expm1|fbfc2c7ea7d2c5ea0|fbfc177d458ee9224',
    'expm1|fbfed8669e138fd56|fbfe347ff684f8a5b',
    'expm1|fbfe6fbd8e3f2c9f8|fbfe065837e6158eb',
    'expm1|f3fefef889ac7f90e|f3ffb67b98644f72f',
    'log|f0000000000000000|!ValueError:math domain error',
    'log|f8000000000000000|!ValueError:math domain error',
    'log|f7ff0000000000000|f7ff0000000000000',
    'log|ffff0000000000000|!ValueError:math domain error',
    'log|nan|nan',
    'log|f3ff0000000000000|f0000000000000000',
    'log|fbff0000000000000|!ValueError:math domain error',
    'log|f3fe0000000000000|fbfe62e42fefa39ef',
    'log|fbfe0000000000000|!ValueError:math domain error',
    'log|f4000000000000000|f3fe62e42fefa39ef',
    'log|fc000000000000000|!ValueError:math domain error',
    'log|f3ff8000000000000|f3fd9f323ecbf984c',
    'log|fbff8000000000000|!ValueError:math domain error',
    'log|f4008000000000000|f3ff193ea7aad030b',
    'log|fc008000000000000|!ValueError:math domain error',
    'log|f4024000000000000|f40026bb1bbb55516',
    'log|f4059000000000000|f40126bb1bbb55516',
    'log|f408f400000000000|f401ba18a998fffa0',
    'log|f0000000000000001|fc0874385446d71c3',
    'log|f8000000000000001|!ValueError:math domain error',
    'log|f0010000000000000|fc086232bdd7abcd2',
    'log|f8010000000000000|!ValueError:math domain error',
    'log|f7fefffffffffffff|f40862e42fefa39ef',
    'log|fffefffffffffffff|!ValueError:math domain error',
    'log|f3bc79ca10c924223|fc047069e2aa2aa5b',
    'log|fbbc79ca10c924223|!ValueError:math domain error',
    'log|f3e45798ee2308c3a|fc0326bb1bbb55516',
    'log|f4480f0cf064dd592|f40495414621954fe',
    'log|fc480f0cf064dd592|!ValueError:math domain error',
    'log|f7e37e43c8800759c|f4085963447f87fb5',
    'log|f400921fb54442d18|f3ff250d048e7a1bd',
    'log|f3ff921fb54442d18|f3fdce6bb25aa1315',
    'log|f3fe921fb54442d18|fbfceeb95b094c193',
    'log|f401921fb54442d18|f3ffd67f1c864beb4',
    'log|f402921fb54442d18|f40043f89a3f0edd6',
    'log|fc00921fb54442d18|!ValueError:math domain error',
    'log|f4005bf0a8b145769|f3ff0000000000000',
    'log|f40862e42fefa39ef|f401a428494faf1b1',
    'log|f40862e42fefa39f0|f401a428494faf1b1',
    'log|f408633ce8fb9f87d|f401a438475004607',
    'log|f408633ce8fb9f87e|f401a438475004607',
    'log|fc087490a3d70a3d7|!ValueError:math domain error',
    'log|fc08749999999999a|!ValueError:math domain error',
    'log|f408fffffcb923a2a|f401bb9d3b82b0fab',
    'log|f4090000000000000|f401bb9d3beb8c86b',
    'log|fc090c80000000000|!ValueError:math domain error',
    'log|fc090cb999999999a|!ValueError:math domain error',
    'log|fc090cc0000000000|!ValueError:math domain error',
    'log|fc090cc6666666666|!ValueError:math domain error',
    'log|f3fefffffffffffff|fbca0000000000000',
    'log|f3ff0000000000001|f3cafffffffffffff',
    'log|fbfefffffffffffff|!ValueError:math domain error',
    'log|f3feb000000000000|fbfc5bf406b543db2',
    'log|f3fd0000000000000|fbff62e42fefa39ef',
    'log|f3ff4000000000000|f3fcc8ff7c79a9a22',
    'log|f4006db6db6db6db7|f3ff0cc1248b56ccb',
    'log|f4018000000000000|f3ffcab0bfa2a2002',
    'log|f403c000000000000|f400aa85ad6964a23',
    'log|f403a800000000000|f400a3797a863ae2f',
    'log|f403b333333333333|f400a6cfd053f6453',
    'log|f4037000000000000|f4009157dfdd1b3f0',
    'log|f4038000000000000|f40096ca77c922cf9',
    'log|f4065600000000000|f401491104058db1c',
    'log|f406573fae561f647|f401494cbae806136',
    'log|f406573fae561f651|f401494cbae806138',
    'log|f4065800000000000|f40149708cac90484',
    'log|f4069000000000000|f4015317a1b949c53',
    'log|f4069100000000000|f40153408a65fca5e',
    'log|fc069100000000000|!ValueError:math domain error',
    'log|fc069300000000000|!ValueError:math domain error',
    'log|fc065500000000000|!ValueError:math domain error',
    'log|fc066880000000000|!ValueError:math domain error',
    'log|f0003986b3c0cf469|fc0862f1d6695e8ec',
    'log|f00045080ae75f218|fc0862da80194caa3',
    'log|f8003986b3c0cf469|!ValueError:math domain error',
    'log|f4340000000000000|f40425e4f7b2737fa',
    'log|fc3e0000000000000|!ValueError:math domain error',
    'log|f43e0000000000000|f4045d589f2fe5107',
    'log|f3fe6a0902de00d1b|fbfd62e6b3842a25e',
    'log|f433fffffffffffff|f40425e4f7b2737fa',
    'log|f4330000000000002|f404205966f2b4f12',
    'log|fc1e65a0bc0000000|!ValueError:math domain error',
    'log|f54613e4e4803644d|f406c577ca9e87c7b',
    'log|f3be468d5ae5c62b7|fc04667d3e8d4fc78',
    'log|f1b4bf75a253e6d30|fc079651a9177775a',
    'log|f7353adf33ea6b13b|f4081cfcab136ab6e',
    'log|f241994036830bc46|fc0734acab7d5e751',
    'log|f5bd228fa47091499|f40735453100c499c',
    'log|f11052277f894a7e5|fc0804233a02248f0',
    'log|f6f122e61c252a399|f408056160fd2cb61',
    'log|f4ee5aa0cd15c4360|f4064bee356923951',
    'log|f2848210d063d4caa|fc07064abd53249bf',
    'log|f45e9d80a6a8355da|f40509505a03604f2',
    'log|f1268d704e7fd6b18|fc07f8dd4b5fcf150',
    'log|f139642174f96992a|fc07ebcdebb53f5f5',
    'log|f26d7575e091899e1|fc0716447cf877dc8',
    'log|f3866d7998d4cd780|fc054e0f24b3dfb3c',
    'log|f334c53d5ce3aecfd|fc06184677f5e84bb',
    'log|f5c011a80c34f2550|f407374a2f06bb314',
    'log|f2a93c2065d6bdf14|fc06d9b0d4697ce50',
    'log|f1d35d88a81014475|fc07811412a59625d',
    'log|f5c960b042b17ac65|f4073dc82520d94fd',
    'log|f4b202b0218c9af40|f405f055cd359a250',
    'log|f36b00f1693950067|fc059a54138e610e7',
    'log|f35101c1e9935f394|fc05e2672fa9abe7f',
    'log|f0627cf36cfc842fe|fc084061bf403c510',
    'log|f7cd6b40cd3c42522|f40851bcd5daf2185',
    'log|f402acb1fda575240|f4004c294d71aac9e',
    'log|f4042c8c23b816329|f400d026245eb5ecf',
    'log|f403106d73a7a5433|f4006ada337dcb6c9',
    'log|f40439812138ad60d|f400d58d35d41fb22',
    'log|f40383d97994725ef|f400981152ee4eed8',
    'log|f401fb921bf58d519|f400090e6f39e1943',
    'log|f404365e36a695d21|f400d443bd13c3faa',
    'log|f403e25a782c6e88d|f400b3fab3a60561b',
    'log|f4043dac00f0704ee|f400d73dee95e5d4c',
    'log|f404068624d32bfc2|f400bed5d7bdb17e9',
    'log|f40389dd700c1f79e|f4009a09a628781ec',
    'log|f403d69809a8eba40|f400b0d1f004bca13',
    'log|f403f4f998a2cf056|f400b8d3ece2e7d5a',
    'log|f40422f0e9c6fc122|f400cbfdadf96fb28',
    'log|f4036fdc32ce9b61a|f400914b6b5d56b86',
    'log|f403e3f26b3aab1a0|f400b466c7712d136',
    'log|f40427af62d18726d|f400ce0fadf3d009d',
    'log|f403212a75067f8f1|f400727c14e4ac9ca',
    'log|f4026c5cc6c48552d|f40037594ff45c7ee',
    'log|f4039861c63e9fd43|f4009eabaced0590c',
    'log|f4038cf5bfe5637c5|f4009b0a21b7dbe58',
    'log|f4039245a711b3453|f4009cbdb9a8f5ee4',
    'log|f4032fe4fe416cc17|f40078d800d215757',
    'log|f403f0f6851130033|f400b7cc72f50951c',
    'log|f4014a65701eb5c87|f3ffa4336b24062e0',
    'log|f3fefffcae341db2b|fbefa8e751c56cda0',
    'log|f3ff0046c59c11068|f3f51aef56250c0d7',
    'log|f3feffffffd3329d8|fbe3666b140fae7d4',
    'log|f3ff0000000009dbd|f3da3b79fffff9ecf',
    'log|f3ff000000001eabd|f3dbeabcffffe29a4',
    'log|f3ff0005159596813|f3f145622a76074cc',
    'log|f3ff0000000002457|f3d822b7fffffeb5e',
    'log|f3ff000000043e523|f3e10f948bfdbfc85',
    'log|f3fefc1964864d4c8|fbf7f53725b16f36f',
    'log|f3feffffffffff4f5|fbd561600000003d0',
    'log|f3ff00007dac096a5|f3edf6afaa467ec48',
    'log|f3fefff4be8aab171|fbf16832a032899b5',
    'log|f3ff001dc06b9cea7|f3f3dbeb12ab03301',
    'log|f3fefffffffff23a2|fbd9b8bc000005ed9',
    'log|f3ff00000004413d6|f3e1104f57fdbcaea',
    'log|f3ff00002ce7cb6fc|f3ec673e3bfc04728',
    'log|f3ff0018ebd32164f|f3f38ea9cad20eac0',
    'log|f3ff0000006612a44|f3e5984a90ae9a47a',
    'log|f3feffffd3202bf2e|fbeb66feb0246a1a9',
    'log|f3fefff37fe08bcdc|fbf19008d0b334348',
    'log|f3ff024d73aa78121|f3f825688b3c426b4',
    'log|f3ff00000000012ba|f3d72b9fffffff50b',
    'log|f3ff0000000000e80|f3d6cfffffffff2dc',
    'log|f3ff0000014971619|f3e7497160bc05b14',
    'log|f3ff0000008ab1a6d|f3e615634d54dbfd0',
    'log2|f0000000000000000|!ValueError:math domain error',
    'log2|f8000000000000000|!ValueError:math domain error',
    'log2|f7ff0000000000000|f7ff0000000000000',
    'log2|ffff0000000000000|!ValueError:math domain error',
    'log2|nan|nan',
    'log2|f3ff0000000000000|f0000000000000000',
    'log2|fbff0000000000000|!ValueError:math domain error',
    'log2|f3fe0000000000000|fbff0000000000000',
    'log2|fbfe0000000000000|!ValueError:math domain error',
    'log2|f4000000000000000|f3ff0000000000000',
    'log2|fc000000000000000|!ValueError:math domain error',
    'log2|f3ff8000000000000|f3fe2b803473f7ad1',
    'log2|fbff8000000000000|!ValueError:math domain error',
    'log2|f4008000000000000|f3ff95c01a39fbd68',
    'log2|fc008000000000000|!ValueError:math domain error',
    'log2|f4024000000000000|f400a934f0979a371',
    'log2|f4059000000000000|f401a934f0979a371',
    'log2|f408f400000000000|f4023ee7b471b3a95',
    'log2|f0000000000000001|fc090c80000000000',
    'log2|f8000000000000001|!ValueError:math domain error',
    'log2|f0010000000000000|fc08ff00000000000',
    'log2|f8010000000000000|!ValueError:math domain error',
    'log2|f7fefffffffffffff|f4090000000000000',
    'log2|fffefffffffffffff|!ValueError:math domain error',
    'log2|f3bc79ca10c924223|fc0509c1165ec0627',
    'log2|fbbc79ca10c924223|!ValueError:math domain error',
    'log2|f3e45798ee2308c3a|fc03a934f0979a371',
    'log2|f4480f0cf064dd592|f405245465683a05e',
    'log2|fc480f0cf064dd592|!ValueError:math domain error',
    'log2|f7e37e43c8800759c|f408f24a09f1a8b89',
    'log2|f400921fb54442d18|f3ffa6c873498ddf7',
    'log2|f3ff921fb54442d18|f3fe4d90e6931bbee',
    'log2|f3fe921fb54442d18|fbfd64de32d9c8824',
    'log2|f401921fb54442d18|f400536439a4c6efc',
    'log2|f402921fb54442d18|f400d36439a4c6efc',
    'log2|fc00921fb54442d18|!ValueError:math domain error',
    'log2|f4005bf0a8b145769|f3ff71547652b82fe',
    'log2|f40862e42fefa39ef|f4022f14588b1f44a',
    'log2|f40862e42fefa39f0|f4022f14588b1f44a',
    'log2|f408633ce8fb9f87d|f4022f1fe1bdbae69',
    'log2|f408633ce8fb9f87e|f4022f1fe1bdbae69',
    'log2|fc087490a3d70a3d7|!ValueError:math domain error',
    'log2|fc08749999999999a|!ValueError:math domain error',
    'log2|f408fffffcb923a2a|f4023fffffb45c796',
    'log2|f4090000000000000|f4024000000000000',
    'log2|fc090c80000000000|!ValueError:math domain error',
    'log2|fc090cb999999999a|!ValueError:math domain error',
    'log2|fc090cc0000000000|!ValueError:math domain error',
    'log2|fc090cc6666666666|!ValueError:math domain error',
    'log2|f3fefffffffffffff|fbca71547652b82fe',
    'log2|f3ff0000000000001|f3cb71547652b82fd',
    'log2|fbfefffffffffffff|!ValueError:math domain error',
    'log2|f3feb000000000000|fbfcf5fd8a9063e35',
    'log2|f3fd0000000000000|fc000000000000000',
    'log2|f3ff4000000000000|f3fd49a784bcd1b8b',
    'log2|f4006db6db6db6db7|f3ff83bb1144b3e89',
    'log2|f4018000000000000|f4004ae00d1cfdeb4',
    'log2|f403c000000000000|f40133abb3faa0216',
    'log2|f403a800000000000|f4012e963fac9c0ea',
    'log2|f403b333333333333|f40130fe8572e5294',
    'log2|f4037000000000000|f40121820a01ac755',
    'log2|f4038000000000000|f4012570068e7ef5a',
    'log2|f4065600000000000|f401dabe18797f1f5',
    'log2|f406573fae561f647|f401db143ec98a8b7',
    'log2|f406573fae561f651|f401db143ec98a8ba',
    'log2|f4065800000000000|f401db47ebf73882a',
    'log2|f4069000000000000|f401e934f0979a371',
    'log2|f4069100000000000|f401e96ff577c92f3',
    'log2|fc069100000000000|!ValueError:math domain error',
    'log2|fc069300000000000|!ValueError:math domain error',
    'log2|fc065500000000000|!ValueError:math domain error',
    'log2|fc066880000000000|!ValueError:math domain error',
    'log2|f0003986b3c0cf469|fc090009d8bb32c52',
    'log2|f00045080ae75f218|fc08fff20659e0269',
    'log2|f8003986b3c0cf469|!ValueError:math domain error',
    'log2|f4340000000000000|f404a800000000000',
    'log2|fc3e0000000000000|!ValueError:math domain error',
    'log2|f43e0000000000000|f404f800000000000',
    'log2|f3fe6a0902de00d1b|fbfe0001d03eb60d8',
    'log2|f433fffffffffffff|f404a800000000000',
    'log2|f4330000000000002|f404a000000000000',
    'log2|fc1e65a0bc0000000|!ValueError:math domain error',
    'log2|f66bd9c14454286eb|f4083671a9e4722d9',
    'log2|f7c055e4d6c6e2290|f408e0b56d85ee910',
    'log2|f0e5702592ba4a250|fc088cbce91234602',
    'log2|f0a16b48cf2879f3a|fc08aebf5d9d010b2',
    'log2|f28eb4b3f2bfebb53|fc07703abff688823',
    'log2|f2c869c6d4e99fd22|fc07368044719e356',
    'log2|f4159bcad4198ad80|f4036af8ed26925c4',
    'log2|f4066c4da1fd70b02|f401e093643dc6d63',
    'log2|f4f74a035bdf7bae4|f406f0bb961a7f6f2',
    'log2|f6df366818d1c7c9a|f4087023960385081',
    'log2|f12435e91d997bf19|fc086d5cb596eb3ba',
    'log2|f1e40d3cc7cbb12c9|fc080d76b09d5e9d9',
    'log2|f7c245dde029cdc5a|f408e1ac8fca4c0aa',
    'log2|f0de2c30512f57096|fc08906298563efd8',
    'log2|f195bf7a020cc0eb3|fc083498dfdb85f2c',
    'log2|f4ce52239463debd4|f4069ecd8dcf0685a',
    'log2|f00001552d1f60a64|fc0901657ae7c46f7',
    'log2|f7cd1374ea3ea60e0|f408e70d86fab16ca',
    'log2|f2d21ace664b6366a|fc072cdb386e43be2',
    'log2|f42e7562b8da2041c|f4047c5b2eab343a6',
    'log2|f36dcfc7f672e5035|fc0622490ff1ad808',
    'log2|f0474e4c1b3e66580|fc08dbceb8b7d1ff4',
    'log2|f00b20eef05aafc7a|fc08f9e9a6f02d389',
    'log2|f0206ea8125f224ad|fc08ef3da8d2bdf2e',
    'log2|f00d7b319ce561840|fc08f8b7735fbaf9f',
    'log2|f403a3cd054a21e0c|f4012daafd17d0f53',
    'log2|f401f5755bb0e5e26|f4007c2882d579829',
    'log2|f403c09b16049520e|f40133cba50264b28',
    'log2|f40304bb668432e94|f40101b0ee6a67e99',
    'log2|f400962a962b1cab7|f3ffaa7a2fd82ff1c',
    'log2|f403bbc93c4573afb|f40132cc5174bdec5',
    'log2|f403ae41fbbeca57a|f4012ff08e48b13ac',
    'log2|f4025b2c312c0cb58|f400b841d7f167942',
    'log2|f4020d44769260e3a|f4008954a787d32ff',
    'log2|f40012d0d3659bd08|f3ff1a31b15743de8',
    'log2|f404329a12f297a7d|f40150a77cb0986c5',
    'log2|f4042b453c43aeada|f4014e6b69f91d089',
    'log2|f4038cdfc6f6a9b68|f401287b7f758d15a',
    'log2|f40080cbe4fd2d1ac|f3ff9684012057e2e',
    'log2|f40134f80c88e5132|f40022ba8c6ddd84e',
    'log2|f403760d503c09400|f40123039afb37ad0',
    'log2|f403b77bb2e1823fa|f40131e604ad43975',
    'log2|f402ad587acb3afc4|f400df7cc94c3af46',
    'log2|f4037552317e41161|f40122d55ee8ff9fe',
    'log2|f404034b17fa9cb61|f401412e24769a7f3',
    'log2|f401aed528c98ecf8|f40060203c9d6d804',
    'log2|f402a866f7f1bc8ba|f400dd595277e3059',
    'log2|f403d2aeff693bf2f|f40137717961af426',
    'log2|f40117103eb35d4be|f4000fedf548a85fc',
    'log2|f4032b0c5780ff53a|f4010e59dab532966',
    'log2|f3feffffffffffe64|fbd32931f736903e0',
    'log2|f3ff0000000025f50|f3dcb61557796dcf6',
    'log2|f3ff00000000063c7|f3da1fe584d3eb8db',
    'log2|f3ff0000000f3635a|f3e35f2281c789bb9',
    'log2|f3fefffffcf14e77a|fbe81a4c093d3d198',
    'log2|f3feffffffe34b46e|fbe34b4fbb4cdca18',
    'log2|f3feffffc0ded154e|fbec6c4eb7cc51c0c',
    'log2|f3feffffffdcd7575|fbe395c9a5f70d58d',
    'log2|f3fedc614b0dffd19|fbfbaa1c359f6a6c8',
    'log2|f3fefff9d0b6bcb23|fbf11d8818b788f80',
    'log2|f3feffff79b0b87c8|fbed83895f2c645e2',
    'log2|f3feffffffffff7e1|fbd576eb9d9d38e93',
    'log2|f3feffff5fde823a9|fbedce0a7ed4d6700',
    'log2|f3fefffffffd38536|fbe000aea80db429a',
    'log2|f3fef068a0fe24d0f|fbfa6d7d41a5a50cb',
    'log2|f3ff0000063588ccf|f3ea1ea6d0650e0c4',
    'log2|f3fefffffcf745300|fbe81825635bd514c',
    'log2|f3ff0004b4276c901|f3f1b24a89dd0a14c',
    'log2|f3fefffffffbd452d|fbe08115392135f36',
    'log2|f3ff0000000000652|f3d623c8fa7ad9ca3',
    'log2|f3fefffffff8bcb00|fbe14f4d783655fdc',
    'log2|f3ff000000000018a|f3d41c35ff0da7af3',
    'log2|f3fefffffffffcfd1|fbd8160e92c4efb48',
    'log2|f3ff00bee609356a6|f3f713021262a1c9b',
    'log2|f3feffffffffff898|fbd555eb318a94abe',
    'log10|f0000000000000000|!ValueError:math domain error',
    'log10|f8000000000000000|!ValueError:math domain error',
    'log10|f7ff0000000000000|f7ff0000000000000',
    'log10|ffff0000000000000|!ValueError:math domain error',
    'log10|nan|nan',
    'log10|f3ff0000000000000|f0000000000000000',
    'log10|fbff0000000000000|!ValueError:math domain error',
    'log10|f3fe0000000000000|fbfd34413509f79ff',
    'log10|fbfe0000000000000|!ValueError:math domain error',
    'log10|f4000000000000000|f3fd34413509f79ff',
    'log10|fc000000000000000|!ValueError:math domain error',
    'log10|f3ff8000000000000|f3fc68a288b60b7fc',
    'log10|fbff8000000000000|!ValueError:math domain error',
    'log10|f4008000000000000|f3fde8927964fd5fd',
    'log10|fc008000000000000|!ValueError:math domain error',
    'log10|f4024000000000000|f3ff0000000000000',
    'log10|f4059000000000000|f4000000000000000',
    'log10|f408f400000000000|f4008000000000000',
    'log10|f0000000000000001|fc07434e6420f4374',
    'log10|f8000000000000001|!ValueError:math domain error',
    'log10|f0010000000000000|fc0733a7146f72a42',
    'log10|f8010000000000000|!ValueError:math domain error',
    'log10|f7fefffffffffffff|f40734413509f79ff',
    'log10|fffefffffffffffff|!ValueError:math domain error',
    'log10|f3bc79ca10c924223|fc034000000000000',
    'log10|fbbc79ca10c924223|!ValueError:math domain error',
    'log10|f3e45798ee2308c3a|fc020000000000000',
    'log10|f4480f0cf064dd592|f4036000000000000',
    'log10|fc480f0cf064dd592|!ValueError:math domain error',
    'log10|f7e37e43c8800759c|f4072c00000000000',
    'log10|f400921fb54442d18|f3fdfd14db31ba3ba',
    'log10|f3ff921fb54442d18|f3fc91a74c4f85377',
    'log10|f3fe921fb54442d18|fbfbadb63b88d410d',
    'log10|f401921fb54442d18|f3fe98ab081dd8edd',
    'log10|f402921fb54442d18|f3ff1965d1516a5ee',
    'log10|fc00921fb54442d18|!ValueError:math domain error',
    'log10|f4005bf0a8b145769|f3fdbcb7b1526e50e',
    'log10|f40862e42fefa39ef|f4006cf1ad7ce0276',
    'log10|f40862e42fefa39f0|f4006cf1ad7ce0276',
    'log10|f408633ce8fb9f87d|f4006cff917dfd1a4',
    'log10|f408633ce8fb9f87e|f4006cff917dfd1a4',
    'log10|fc087490a3d70a3d7|!ValueError:math domain error',
    'log10|fc08749999999999a|!ValueError:math domain error',
    'log10|f408fffffcb923a2a|f400815181f16185c',
    'log10|f4090000000000000|f4008151824c7587f',
    'log10|fc090c80000000000|!ValueError:math domain error',
    'log10|fc090cb999999999a|!ValueError:math domain error',
    'log10|fc090cc0000000000|!ValueError:math domain error',
    'log10|fc090cc6666666666|!ValueError:math domain error',
    'log10|f3fefffffffffffff|fbc8bcb7b1526e50e',
    'log10|f3ff0000000000001|f3c9bcb7b1526e50d',
    'log10|fbfefffffffffffff|!ValueError:math domain error',
    'log10|f3feb000000000000|fbfb2e3a740b7800e',
    'log10|f3fd0000000000000|fbfe34413509f79ff',
    'log10|f3ff4000000000000|f3fb8cf183886480d',
    'log10|f4006db6db6db6db7|f3fdd2dfd39ade180',
    'log10|f4018000000000000|f3fe8e69d7377a7fe',
    'log10|f403c000000000000|f3ff7278f2e0c231f',
    'log10|f403a800000000000|f3ff6c59d772b9bc4',
    'log10|f403b333333333333|f3ff6f3fe85eaf796',
    'log10|f4037000000000000|f3ff5c9a3209bf97f',
    'log10|f4038000000000000|f3ff61558620b90fe',
    'log10|f4065600000000000|f4001dd2d1091d607',
    'log10|f406573fae561f647|f4001e06af0e0e0da',
    'log10|f406573fae561f651|f4001e06af0e0e0dc',
    'log10|f4065800000000000|f4001e25cbd05f6fa',
    'log10|f4069000000000000|f400268826a13ef40',
    'log10|f4069100000000000|f40026abaf1456d28',
    'log10|fc069100000000000|!ValueError:math domain error',
    'log10|fc069300000000000|!ValueError:math domain error',
    'log10|fc065500000000000|!ValueError:math domain error',
    'log10|fc066880000000000|!ValueError:math domain error',
    'log10|f0003986b3c0cf469|fc07344d104d427de',
    'log10|f00045080ae75f218|fc073438cb146442c',
    'log10|f8003986b3c0cf469|!ValueError:math domain error',
    'log10|f4340000000000000|f402fe8bffd88220e',
    'log10|fc3e0000000000000|!ValueError:math domain error',
    'log10|f43e0000000000000|f4032f703035cfc17',
    'log10|f3fe6a0902de00d1b|fbfc3443640baac38',
    'log10|f433fffffffffffff|f402fe8bffd88220e',
    'log10|f4330000000000002|f402f4e9f6303263e',
    'log10|fc1e65a0bc0000000|!ValueError:math domain error',
    'log10|f1f6c2f75f0bc2187|fc06392e7353a3de3',
    'log10|f29570d5787014b93|fc05b341cf5db8fc8',
    'log10|f39d9635164175c78|fc03d4ce918352a12',
    'log10|f1f2339a3f1222d85|fc063bec07e718824',
    'log10|f21ecf4ee9970dd1b|fc0621135a3d32d32',
    'log10|f18d4c81b794fa2eb|fc0678a99540f31c6',
    'log10|f3f0c480ff96f76f6|fc01112804e580dc0',
    'log10|f0843f4b9b2e75a0f|fc070c1f2c8cc0eac',
    'log10|f2f520bdf9e401037|fc0540163aceda6e4',
    'log10|f4f22eef6f93e34c8|f40524e4c2aba2895',
    'log10|f205ccdaf2415ca93|fc063021b7838296e',
    'log10|f1f82b284c7f5e1ab|fc06385574f51d9a3',
    'log10|f1d34366d9fd8867a|fc064e8ad778d04df',
    'log10|f74377068f3beccee|f406f7a75f16efdbf',
    'log10|f5a2472b3412fa5ca|f405f8f3d07fe50f1',
    'log10|f3ee3db435a980dd6|fc014184bf72f179a',
    'log10|f4875b66b1a1e2cd7|f4044894d45f77593',
    'log10|f5a353a4f038b2158|f405fa38b632cdd7d',
    'log10|f1d97adefea6f3125|fc064acae0c5e745a',
    'log10|f0fdcaf3e0b3abe12|fc06cf14425ad63a1',
    'log10|f5275d8aee454b17c|f40564f5e6fe86525',
    'log10|f7848f9004cedb058|f4070f6bdef7197ea',
    'log10|f6be84b380da1b054|f406a79c65a07601c',
    'log10|f60951839544154db|f4063a83f281dbf90',
    'log10|f308a1b4967b7c020|fc0528912e7509013',
    'log10|f403b859f3c8ce308|f3ff708ed3d93821b',
    'log10|f4032d6dda27709f2|f3ff466aac6b48163',
    'log10|f4021987a975d0e6c|f3fee385111277f3e',
    'log10|f400983c832707612|f3fe01e53177d6540',
    'log10|f4035ec8ec8c9963a|f3ff574696dd5303d',
    'log10|f401c20f51940e560|f3feb1b5d166bb482',
    'log10|f403eeb91bdbd1382|f3ff7d80831e1d277',
    'log10|f401c8ebfe0bdb90a|f3feb5132dc89d5d7',
    'log10|f403ae0042d3bbb12|f3ff6de9d9591bd47',
    'log10|f4026670772536854|f3ff0c9cacafc899d',
    'log10|f4031b3443d640112|f3ff3f7b98156d13f',
    'log10|f401e294d8fb88e9f|f3fec139587a374e0',
    'log10|f40157f128a5bf77e|f3fe75ea9294cc3cc',
    'log10|f4041cd1810331247|f3ff8d2da9cf9a8ff',
    'log10|f401f1ee4b528cd73|f3fec82fb774bccd4',
    'log10|f402968fe551bbfa4|f3ff1a9e3afeab8f6',
    'log10|f40176dfba498fdb1|f3fe8910aa5c3c56e',
    'log10|f40179187e55c4636|f3fe8a61095f0c9c5',
    'log10|f40431d863013539f|f3ff9518f00914a9c',
    'log10|f4023ce642e4a5f53|f3fefdd5c3b367ed1',
    'log10|f403539a7d9b048ec|f3ff53ac9516b1ea5',
    'log10|f4030dab177ec849a|f3ff3a09a9f1d1f23',
    'log10|f4014c2d1d6158055|f3fe6e2d327b7baba',
    'log10|f4038aa3a6360c28a|f3ff645f5fe14f5f2',
    'log10|f402d266423b2651c|f3ff29e2379614cce',
    'log10|f3ff0000000000ba3|f3d54370d9472325d',
    'log10|f3ff0000001eb4dd0|f3e2aabdbebdbfdc9',
    'log10|f3fefba37dd0aff29|fbf6e6f8749cd93f0',
    'log10|f3feffffffd54ad4e|fbe228c36f95bd064',
    'log10|f3feffffd059aa9c3|fbea4b1ac36e42f6c',
    'log10|f3ff0000000022c24|f3dae30ebf79dacc5',
    'log10|f3ff0000000415e7e|f3dfc63b296a2e50f',
    'log10|f3ff000000001d4c5|f3da972b04c2fbc0c',
    'log10|f3fefffffffffef02|fbd4d84b95716b659',
    'log10|f3ff0001f2b0d33e1|f3eeb1269c3620670',
    'log10|f3fefffffffffe22f|fbd59e5f0870d71ad',
    'log10|f3fefcfc465f44a46|fbf6502581c1bbf54',
    'log10|f3ff01b6ccb4da1cd|f3f67bddc11529b03',
    'log10|f3feffffffffff298|fbd4749fea1391bcd',
    'log10|f3fefffffd0ec30b4|fbe647208e240a4f3',
    'log10|f3feffffed41a8f5a|fbe9047c94d36d0a1',
    'log10|f3fefffffffffea88|fbd52a5c3d370de6e',
    'log10|f3fefffffffffe458|fbd58059c2007e7d7',
    'log10|f3ff000484d1c0357|f3eff6620811d7058',
    'log10|f3fefffffa841cf12|fbe730d9a6d2f7321',
    'log10|f3fefd53712065cc6|fbf62a1431a0981f2',
    'log10|f3feffffffffff58b|fbd422a6ce142fe8c',
    'log10|f3ff00954f6b51ddb|f3f503155ac2b5e9e',
    'log10|f3ff0000356911183|f3eb73220c48de519',
    'log10|f3ff00000000020ec|f3d6c9877c0e2c67d',
    'log1p|f0000000000000000|f0000000000000000',
    'log1p|f8000000000000000|f8000000000000000',
    'log1p|f7ff0000000000000|f7ff0000000000000',
    'log1p|ffff0000000000000|!ValueError:math domain error',
    'log1p|nan|nan',
    'log1p|f3ff0000000000000|f3fe62e42fefa39ef',
    'log1p|fbff0000000000000|!ValueError:math domain error',
    'log1p|f3fe0000000000000|f3fd9f323ecbf984c',
    'log1p|fbfe0000000000000|fbfe62e42fefa39ef',
    'log1p|f4000000000000000|f3ff193ea7aad030a',
    'log1p|fc000000000000000|!ValueError:math domain error',
    'log1p|f3ff8000000000000|f3fed5240f0e0e078',
    'log1p|fbff8000000000000|!ValueError:math domain error',
    'log1p|f4008000000000000|f3ff62e42fefa39ef',
    'log1p|fc008000000000000|!ValueError:math domain error',
    'log1p|f4024000000000000|f40032ee3b77f374c',
    'log1p|f4059000000000000|f401275e2271bba31',
    'log1p|f408f400000000000|f401ba2909ce4f864',
    'log1p|f0000000000000001|f0000000000000001',
    'log1p|f8000000000000001|f8000000000000001',
    'log1p|f0010000000000000|f0010000000000000',
    'log1p|f8010000000000000|f8010000000000000',
    'log1p|f7fefffffffffffff|f40862e42fefa39ef',
    'log1p|fffefffffffffffff|!ValueError:math domain error',
    'log1p|f3bc79ca10c924223|f3bc79ca10c924223',
    'log1p|fbbc79ca10c924223|fbbc79ca10c924223',
    'log1p|f3e45798ee2308c3a|f3e45798ee0636111',
    'log1p|f4480f0cf064dd592|f40495414621954fe',
    'log1p|fc480f0cf064dd592|!ValueError:math domain error',
    'log1p|f7e37e43c8800759c|f4085963447f87fb5',
    'log1p|f400921fb54442d18|f3ff6bcbed09f00af',
    'log1p|f3ff921fb54442d18|f3fee3703db0ab11a',
    'log1p|f3fe921fb54442d18|f3fe28c6c3a79fe29',
    'log1p|f401921fb54442d18|f3fffc4e3465e2150',
    'log1p|f402921fb54442d18|f4004dc5a3bbe7b13',
    'log1p|fc00921fb54442d18|!ValueError:math domain error',
    'log1p|f4005bf0a8b145769|f3ff5031eafefb049',
    'log1p|f40862e42fefa39ef|f401a43f5a6e6b0c2',
    'log1p|f40862e42fefa39f0|f401a43f5a6e6b0c3',
    'log1p|f408633ce8fb9f87d|f401a44f52acf2bdf',
    'log1p|f408633ce8fb9f87e|f401a44f52acf2bdf',
    'log1p|fc087490a3d70a3d7|!ValueError:math domain error',
    'log1p|fc08749999999999a|!ValueError:math domain error',
    'log1p|f408fffffcb923a2a|f401bbad398320706',
    'log1p|f4090000000000000|f401bbad39ebe1cc1',
    'log1p|fc090c80000000000|!ValueError:math domain error',
    'log1p|fc090cb999999999a|!ValueError:math domain error',
    'log1p|fc090cc0000000000|!ValueError:math domain error',
    'log1p|fc090cc6666666666|!ValueError:math domain error',
    'log1p|f3fefffffffffffff|f3fe62e42fefa39ef',
    'log1p|f3ff0000000000001|f3fe62e42fefa39f0',
    'log1p|fbfefffffffffffff|fc0425e4f7b2737fa',
    'log1p|f3feb000000000000|f3fe393e0d3562a1a',
    'log1p|f3fd0000000000000|f3fcc8ff7c79a9a22',
    'log1p|f3ff4000000000000|f3fe9f323ecbf984c',
    'log1p|f4006db6db6db6db7|f3ff5994cc1d4aec9',
    'log1p|f4018000000000000|f3fff2272ae325a57',
    'log1p|f403c000000000000|f400af038cbcdfe1f',
    'log1p|f403a800000000000|f400a8373f3b76f6a',
    'log1p|f403b333333333333|f400ab6ee70f0aba2',
    'log1p|f4037000000000000|f40096ca77c922cf9',
    'log1p|f4038000000000000|f4009c041f7ed8d33',
    'log1p|f4065600000000000|f40149708cac90484',
    'log1p|f406573fae561f647|f40149abead7a23b4',
    'log1p|f406573fae561f651|f40149abead7a23b6',
    'log1p|f4065800000000000|f40149cf878c47a87',
    'log1p|f4069000000000000|f401536958fd351f0',
    'log1p|f4069100000000000|f40153920da021498',
    'log1p|fc069100000000000|!ValueError:math domain error',
    'log1p|fc069300000000000|!ValueError:math domain error',
    'log1p|fc065500000000000|!ValueError:math domain error',
    'log1p|fc066880000000000|!ValueError:math domain error',
    'log1p|f0003986b3c0cf469|f0003986b3c0cf469',
    'log1p|f00045080ae75f218|f00045080ae75f218',
    'log1p|f8003986b3c0cf469|f8003986b3c0cf469',
    'log1p|f4340000000000000|f40425e4f7b2737fa',
    'log1p|fc3e0000000000000|!ValueError:math domain error',
    'log1p|f43e0000000000000|f4045d589f2fe5107',
    'log1p|f3fe6a0902de00d1b|f3fe11d0c8d5b2679',
    'log1p|f433fffffffffffff|f40425e4f7b2737fa',
    'log1p|f4330000000000002|f404205966f2b4f12',
    'log1p|fc1e65a0bc0000000|!ValueError:math domain error',
    'log1p|f7945503eb2316102|f4083df38c2604264',
    'log1p|f05e17a7313fb2ef2|f05e17a7313fb2ef2',
    'log1p|f7b65bd727b460042|f40849bea91698ddc',
    'log1p|f5b940265019e814c|f40732983bf615026',
    'log1p|f658094e65c80d655|f407a09dfe6288fff',
    'log1p|f7ce2e8fe41c1788a|f40851fe287874c15',
    'log1p|f0152c9af4d2d09cc|f0152c9af4d2d09cc',
    'log1p|f00a54c6a45b9287a|f00a54c6a45b9287a',
    'log1p|f2eb012199fca136c|f2eb012199fca136c',
    'log1p|f07b12a6128c6b298|f07b12a6128c6b298',
    'log1p|f26b736d72833ce96|f26b736d72833ce96',
    'log1p|f25e407fe54b6297a|f25e407fe54b6297a',
    'log1p|f4cd158843aa9f856|f4061dbcf7ec90cd6',
    'log1p|f3dd0e717d0d9f0f6|f3dd0e717d0d7b58f',
    'log1p|f1340e08bec6ed506|f1340e08bec6ed506',
    'log1p|f5590c109530d0757|f406dfbffcd015847',
    'log1p|f78c6c65c215ff793|f4083b3640e12ff8f',
    'log1p|f0557c75e2fb6e3e0|f0557c75e2fb6e3e0',
    'log1p|f0bef3e4b8af9dac5|f0bef3e4b8af9dac5',
    'log1p|f0000028e576b98e0|f0000028e576b98e0',
    'log1p|f58ec7edbbfd03e02|f4071524940a7e9db',
    'log1p|f44604e718ace61dc|f40489dbff0383b93',
    'log1p|f2286df00c27d30e0|f2286df00c27d30e0',
    'log1p|f118907c55b740bef|f118907c55b740bef',
    'log1p|f0370e31b7206cf4a|f0370e31b7206cf4a',
    'log1p|fbfc96f301c0bc4d8|fbfcc5afee23bbb83',
    'log1p|f3fece35548c99c52|f3fe495eb028c7f9b',
    'log1p|f3feeeae82b74e5b4|f3fe5a287bb4c6e84',
    'log1p|fbfed68796652d2f2|fc0041b54f4f362ec',
    'log1p|f3fb412e136b3abf0|f3fb35359f7e495da',
    'log1p|f3fdefee6c6da9ed8|f3fd946d6a6635b02',
    'log1p|f3fda8a3492c93a80|f3fd633ba1b67d786',
    'log1p|f3fc4eadf6ddc55d8|f3fc35fd48c97906c',
    'log1p|f3f80ccbd77113500|f3f80bb324b806752',
    'log1p|f3fe46d00e91af8d0|f3fdf982c077da68e',
    'log1p|fbfdc38ccab39e724|fbfe29c07199a128a',
    'log1p|fbfe97f9b78346310|fbff97fc9385e7b68',
    'log1p|f3fe195b5c42d8a56|f3fdc0759442a9995',
    'log1p|f3fe4fd305d64715c|f3fe023a01af6d10b',
    'log1p|f3fe35e74832f51d0|f3fde4a84f41274d0',
    'log1p|fbfe18c1dcbead92e|fbfe96f7755023e2a',
    'log1p|fbfa6bac2384378c0|fbfa73fdef9a333fa',
    'log1p|f3fe135c260adf6b0|f3fdb8b086cf3dbff',
    'log1p|fbfe81c57ef433b4e|fbff66758387f00c5',
    'log1p|f3fd75abf26b7ae08|f3fd3e8eb31e5b680',
    'log1p|fbfdaab38f6d86f6c|fbfe13fef8ff97499',
    'log1p|fbfd5847955026b44|fbfda3a0119332ac6',
    'log1p|fbfd7a228a1f04ab4|fbfdd7f13c4f18bb4',
    'log1p|fbfd8f221aa231784|fbfdf9c9a896aed10',
    'log1p|fbfa8617a03f94500|fbfa8faf98febdefb',
    'log1p|f39a2a60fd4721c7a|f39a2a60fd4721c7a',
    'log1p|fba008d9a4ed48296|fba008d9a4ed48296',
    'log1p|fbaf1508236085dc0|fbaf1508236085dc0',
    'log1p|fba16ecfcc8db0cd1|fba16ecfcc8db0cd1',
    'log1p|fbf1584dc1d91a88f|fbf158516008357bb',
    'log1p|f3d1cff0371ad07ac|f3d1cff0371ad0743',
    'log1p|fbeac3eb246980c78|fbeac3eb30e09aa60',
    'log1p|f3c425e2a00bed39d|f3c425e2a00bed39d',
    'log1p|fbdd0c09a8e772718|fbdd0c09a8e795860',
    'log1p|fbf399494e030bfd3|fbf3995dc23a61527',
    'log1p|f3a810fe36b811d65|f3a810fe36b811d65',
    'log1p|f3c9290f96f076bad|f3c9290f96f076bad',
    'log1p|f3ea140fa08e952ac|f3ea140f9be7ce78e',
    'log1p|f3cfcdd9626e4536d|f3cfcdd9626e45353',
    'log1p|f39e41f837156f1f9|f39e41f837156f1f9',
    'log1p|fbf16f929357c69ac|fbf16f96b2f2bd2ff',
    'log1p|f39c4c9714e03d623|f39c4c9714e03d623',
    'log1p|fbe68dbd34ffaf2f6|fbe68dbd359a2c484',
    'log1p|fbdc1732064d89f21|fbdc1732064d9cf9f',
    'log1p|f3b879e4ad15a63dd|f3b879e4ad15a63dd',
    'log1p|f3d01d4603892f981|f3d01d4603892f96d',
    'log1p|f3eb6d32866c61f61|f3eb6d3276249a038',
    'log1p|fbf3d0c42c614730f|fbf3d0de8c9dcc7f6',
    'log1p|f3de50d38fb2ef0c0|f3de50d38fb280410',
    'log1p|fbf4b33bf88ccce7b|fbf4b36a3e6902033',
    'log1p|f402870d8fd9e4430|f4004a77293cef4f6',
    'log1p|f4038f73400552df1|f400a0ddf8968367a',
    'log1p|f402a5827a2b58e7d|f400535d2a86a13e4',
    'log1p|f404262eb6a3fd977|f400d0d7ecd76fe3a',
    'log1p|f4018b87c04eeb206|f3fff8a88acddd8f6',
    'log1p|f402d960605f69701|f400613983fa5412c',
    'log1p|f403d5d55858552df|f400b4e642c3b0a1b',
    'log1p|f4041050fd534c033|f400c73aa5eeb79f0',
    'log1p|f40402b0f81e08bda|f400c0d9ea0cecc79',
    'log1p|f403c4e7ab0b611e6|f400b05c1f7764cea',
    'log1p|f4042832241bdff02|f400d1b1874c19307',
    'log1p|f403cf427a2569fc5|f400b327db7bb85c5',
    'log1p|f4038ae8ddca15b78|f4009f75dea987e36',
    'log1p|f403a635563a45971|f400a7b18b99df9a3',
    'log1p|f4040f0373f614994|f400c6a1fdc927685',
    'log1p|f4029953d8120901c|f4004fe0ea41a7a18',
    'log1p|f4041ba19fdf75255|f400cc4b54f9d49ce',
    'log1p|f4005bf5f08de58ff|f3ff5034c21fa0330',
    'log1p|f4036921c79a8e7bc|f400947b170b4643c',
    'log1p|f401324b18f5cfd05|f3ffc162b5c202319',
    'log1p|f40301f14cd044ec4|f4006b8fed3ba84b0',
    'log1p|f4041e0933183df75|f400cd5868099d701',
    'log1p|f4025ea68a16e6529|f4003d9e10940ad31',
    'log1p|f4032a2a4a5e4f41a|f4007d19283260e48',
    'log1p|f40438092f91828d2|f400d830e04641d60',
    'erf|f0000000000000000|f0000000000000000',
    'erf|f8000000000000000|f8000000000000000',
    'erf|f7ff0000000000000|f3ff0000000000000',
    'erf|ffff0000000000000|fbff0000000000000',
    'erf|nan|nan',
    'erf|f3ff0000000000000|f3feaf767a741088b',
    'erf|fbff0000000000000|fbfeaf767a741088b',
    'erf|f3fe0000000000000|f3fe0a7ef5c18edd2',
    'erf|fbfe0000000000000|fbfe0a7ef5c18edd2',
    'erf|f4000000000000000|f3fefd9ae142795e3',
    'erf|fc000000000000000|fbfefd9ae142795e3',
    'erf|f3ff8000000000000|f3feeea5557137ae0',
    'erf|fbff8000000000000|fbfeeea5557137ae0',
    'erf|f4008000000000000|f3fefffd1ac4135f9',
    'erf|fc008000000000000|fbfefffd1ac4135f9',
    'erf|f4024000000000000|f3ff0000000000000',
    'erf|f4059000000000000|f3ff0000000000000',
    'erf|f408f400000000000|f3ff0000000000000',
    'erf|f0000000000000001|f0000000000000001',
    'erf|f8000000000000001|f8000000000000001',
    'erf|f0010000000000000|f00120dd750429b6d',
    'erf|f8010000000000000|f80120dd750429b6d',
    'erf|f7fefffffffffffff|f3ff0000000000000',
    'erf|fffefffffffffffff|fbff0000000000000',
    'erf|f3bc79ca10c924223|f3bcaa4a230244ae0',
    'erf|fbbc79ca10c924223|fbbcaa4a230244ae0',
    'erf|f3e45798ee2308c3a|f3e483b547fb79514',
    'erf|f4480f0cf064dd592|f3ff0000000000000',
    'erf|fc480f0cf064dd592|fbff0000000000000',
    'erf|f7e37e43c8800759c|f3ff0000000000000',
    'erf|f400921fb54442d18|f3fefffed62a7bb7c',
    'erf|f3ff921fb54442d18|f3fef2860b4807f6d',
    'erf|f3fe921fb54442d18|f3fe7774985d2d6e2',
    'erf|f401921fb54442d18|f3ff0000000000000',
    'erf|f402921fb54442d18|f3ff0000000000000',
    'erf|fc00921fb54442d18|fbfefffed62a7bb7c',
    'erf|f4005bf0a8b145769|f3fefff0263a46849',
    'erf|f40862e42fefa39ef|f3ff0000000000000',
    'erf|f40862e42fefa39f0|f3ff0000000000000',
    'erf|f408633ce8fb9f87d|f3ff0000000000000',
    'erf|f408633ce8fb9f87e|f3ff0000000000000',
    'erf|fc087490a3d70a3d7|fbff0000000000000',
    'erf|fc08749999999999a|fbff0000000000000',
    'erf|f408fffffcb923a2a|f3ff0000000000000',
    'erf|f4090000000000000|f3ff0000000000000',
    'erf|fc090c80000000000|fbff0000000000000',
    'erf|fc090cb999999999a|fbff0000000000000',
    'erf|fc090cc0000000000|fbff0000000000000',
    'erf|fc090cc6666666666|fbff0000000000000',
    'erf|f3fefffffffffffff|f3feaf767a741088a',
    'erf|f3ff0000000000001|f3feaf767a741088c',
    'erf|fbfefffffffffffff|fbfeaf767a741088a',
    'erf|f3feb000000000000|f3fe88d1cd474a2e0',
    'erf|f3fd0000000000000|f3fd1af54e232d608',
    'erf|f3ff4000000000000|f3fed8865d98abe00',
    'erf|f4006db6db6db6db7|f3fefff90322bb733',
    'erf|f4018000000000000|f3ff0000000000000',
    'erf|f403c000000000000|f3ff0000000000000',
    'erf|f403a800000000000|f3ff0000000000000',
    'erf|f403b333333333333|f3ff0000000000000',
    'erf|f4037000000000000|f3ff0000000000000',
    'erf|f4038000000000000|f3ff0000000000000',
    'erf|f4065600000000000|f3ff0000000000000',
    'erf|f406573fae561f647|f3ff0000000000000',
    'erf|f406573fae561f651|f3ff0000000000000',
    'erf|f4065800000000000|f3ff0000000000000',
    'erf|f4069000000000000|f3ff0000000000000',
    'erf|f4069100000000000|f3ff0000000000000',
    'erf|fc069100000000000|fbff0000000000000',
    'erf|fc069300000000000|fbff0000000000000',
    'erf|fc065500000000000|fbff0000000000000',
    'erf|fc066880000000000|fbff0000000000000',
    'erf|f0003986b3c0cf469|f00040e94dcd9643e',
    'erf|f00045080ae75f218|f0004de4c3c3811e5',
    'erf|f8003986b3c0cf469|f80040e94dcd9643e',
    'erf|f4340000000000000|f3ff0000000000000',
    'erf|fc3e0000000000000|fbff0000000000000',
    'erf|f43e0000000000000|f3ff0000000000000',
    'erf|f3fe6a0902de00d1b|f3fe5d88de69d8f0c',
    'erf|f433fffffffffffff|f3ff0000000000000',
    'erf|f4330000000000002|f3ff0000000000000',
    'erf|fc1e65a0bc0000000|fbff0000000000000',
    'erf|fc038530ae6d19764|fbff0000000000000',
    'erf|f40279dc567f03b0c|f3ff0000000000000',
    'erf|fc0044dbe856dd1d0|fbfeffd486fe8f315',
    'erf|fc0422ea3f8a14010|fbff0000000000000',
    'erf|fc0318ae299e2808c|fbff0000000000000',
    'erf|fc03c6ee09a58b698|fbff0000000000000',
    'erf|fc03b46445cc7eeb0|fbff0000000000000',
    'erf|f4041e098b51d458a|f3ff0000000000000',
    'erf|f40249b38fed13060|f3ff0000000000000',
    'erf|f402444b843c10748|f3ff0000000000000',
    'erf|f402bb54c4dab25c0|f3ff0000000000000',
    'erf|fc041b40aaecba914|fbff0000000000000',
    'erf|f403eec8570b8543c|f3ff0000000000000',
    'erf|fc04054b47f8ef4d4|fbff0000000000000',
    'erf|fc04225fd08a5593e|fbff0000000000000',
    'erf|fc037dff290fb2b1a|fbff0000000000000',
    'erf|f4027ac83dd42b68c|f3ff0000000000000',
    'erf|fc023079cda25f15c|fbff0000000000000',
    'erf|fc0310a8ddffd59b8|fbff0000000000000',
    'erf|f40402f1ef664aefe|f3ff0000000000000',
    'erf|f40226324cbfda214|f3ff0000000000000',
    'erf|fc02fe67aa01fd99a|fbff0000000000000',
    'erf|fc02a31e53f97e084|fbff0000000000000',
    'erf|f4013614bead98a58|f3feffffffffeff92',
    'erf|fc011edb8867ad040|fbfefffffffe02838',
    'erf|f3fe453bd79811036|f3fe4311dac8e6aa6',
    'erf|f3fe2f979d87ea5d4|f3fe32527811da4fc',
    'erf|f3fd7fc1530d56b0c|f3fd9d935f9874c9a',
    'erf|fbfe1a1e5256a5678|fbfe20da86db6741a',
    'erf|f3fe701624e35f9a8|f3fe61a43d74d8acc',
    'erf|f3fe5c7f49bf80624|f3fe5418947082b71',
    'erf|f3fda783036081e04|f3fdc3fa2e247b0f4',
    'erf|fbfe10673c13f820a|fbfe18ad7498c5ff7',
    'erf|f3f8f3ec12a125980|f3f91a076c186dee2',
    'erf|fbfe23eb00da3325a|fbfe28ede4b332c3b',
    'erf|f3fd82aa8e1afea7c|f3fda06d503ffe83a',
    'erf|fbfc06ea053592298|fbfc270b8e0dc1e5b',
    'erf|fbfd574669ec0813c|fbfd754f9eb698bad',
    'erf|f3fe4051778bed8b4|f3fe3f579ad0aa8f1',
    'erf|fbfc5ab8d24dd0418|fbfc8387271ed8525',
    'erf|f3fed7932b415158e|f3fe9d52df49ede92',
    'erf|fbfef06f3b9754ef8|fbfea8cd953704336',
    'erf|f3fd1dcd1bc9dcff0|f3fd3a4f74da1b1bf',
    'erf|f3fc0587ad5acd1a0|f3fc258239086da3c',
    'erf|fbfe07dec2fbcbbf0|fbfe115bd23b18386',
    'erf|fbfd3d857815363f8|fbfd5b201653464dd',
    'erf|f3fe6e3402edf901a|f3fe605eec76b841f',
    'erf|f3fbda205ecff4d20|f3fc0a4ea929f08ca',
    'erf|fbfe9e94803b8e12c|fbfe7ee54f53ff7a1',
    'erf|f3fe2e87e75cab3f8|f3fe317a7ec1cba8d',
    'erf|f3d0578cb1b14830f|f3d083a77965baa61',
    'erf|f3b8e2d48e4da3064|f3b91068672497bab',
    'erf|fbe09a0127763ddd8|fbe0cea3facd48894',
    'erf|f3f8face348a4c800|f3f91de95d4cc8950',
    'erf|f3e111b50fce793cf|f3e134d87833214a5',
    'erf|f3dd5e6e06e5fba6a|f3dd8b6aececab9ed',
    'erf|f3a1b974232d67969|f3a1f2208a9eb48f0',
    'erf|f3b067704dc691791|f3b0959547beb3f27',
    'erf|fbdd00c104c3549dd|fbdd21b741593fd93',
    'erf|f3de2faf6fa2ebefd|f3de56ac12dac752a',
    'erf|fbf8915d0907eb527|fbf8c4de12af34d9a',
    'erf|fbf5dbd4f5f8f1133|fbf60c758735aaa48',
    'erf|fbe3f62ff69cefddf|fbe41b54313244cf5',
    'erf|fbd5de61eaa9218c7|fbd60de5fe9830bd2',
    'erf|fbfa2b68b60b74b03|fbfa51b2501a23c2c',
    'erf|f3b04d39b808b0f84|f3b07801322e72e72',
    'erf|f3b6bfab914f871b8|f3b6f92447369ab06',
    'erf|fb9a4688f4f4dee54|fb9a70748d10d9733',
    'erf|fba85431ba0245d52|fba87fde3bb064bee',
    'erf|f3b155b1f60db9ad9|f3b1818fcba0bea63',
    'erf|fbcbbd07b0ee1643e|fbcbf629a21b57153',
    'erf|f3bf5020bee73ea98|f3bf7b479cad62a7c',
    'erf|fbf104678118ff04f|fbf125d5b597c6055',
    'erf|f3e089efd29d0eb37|f3e0bc82950a85516',
    'erf|fba5124a74f1c54f2|fba535810b376ffe8',
    'erf|f40270a6ee98660ab|f3ff0000000000000',
    'erf|f402425a7b2a26a28|f3ff0000000000000',
    'erf|f4022a743ba77c35a|f3ff0000000000000',
    'erf|f403c8debaa61b8ce|f3ff0000000000000',
    'erf|f4038b429b9d1ab2e|f3ff0000000000000',
    'erf|f40435902dd9c20aa|f3ff0000000000000',
    'erf|f403d9cf6debc190c|f3ff0000000000000',
    'erf|f403676794ae84560|f3ff0000000000000',
    'erf|f4025da1250cae545|f3ff0000000000000',
    'erf|f40320061cb19d160|f3ff0000000000000',
    'erf|f4042db6c9f515209|f3ff0000000000000',
    'erf|f4021836e71b38eae|f3ff0000000000000',
    'erf|f402797c8a371011e|f3ff0000000000000',
    'erf|f4036668fa335a44a|f3ff0000000000000',
    'erf|f403b1cb02d33966e|f3ff0000000000000',
    'erf|f402426b85d1e0e05|f3ff0000000000000',
    'erf|f402bd0328a824e27|f3ff0000000000000',
    'erf|f4040ddfdde056ec9|f3ff0000000000000',
    'erf|f3ff67c871ef51270|f3fee8019cbd1448f',
    'erf|f40372e78bb2017b8|f3ff0000000000000',
    'erf|f404219f87cdea2a7|f3ff0000000000000',
    'erf|f40425342d0ca74e8|f3ff0000000000000',
    'erf|f401c9c69b50103b6|f3ff0000000000000',
    'erf|f4036582fb5e2b0fd|f3ff0000000000000',
    'erf|f402fae6e158689e1|f3ff0000000000000',
    'erfc|f0000000000000000|f3ff0000000000000',
    'erfc|f8000000000000000|f3ff0000000000000',
    'erfc|f7ff0000000000000|f0000000000000000',
    'erfc|ffff0000000000000|f4000000000000000',
    'erfc|nan|nan',
    'erfc|f3ff0000000000000|f3fc4226162fbddd5',
    'erfc|fbff0000000000000|f3ffd7bb3d3a08446',
    'erfc|f3fe0000000000000|f3fdeb02147ce245c',
    'erfc|fbfe0000000000000|f3ff853f7ae0c76e9',
    'erfc|f4000000000000000|f3f7328f5ec350e66',
    'erfc|fc000000000000000|f3fffecd70a13caf2',
    'erfc|f3ff8000000000000|f3fa15aaa8ec85205',
    'erfc|fbff8000000000000|f3fff752aab89bd70',
    'erfc|f4008000000000000|f3ef729df65034229',
    'erfc|fc008000000000000|f3fffffe8d6209afd',
    'erfc|f4024000000000000|f36a7d8a7f2a8a2d0',
    'erfc|f4059000000000000|f0000000000000000',
    'erfc|f408f400000000000|f0000000000000000',
    'erfc|f0000000000000001|f3ff0000000000000',
    'erfc|f8000000000000001|f3ff0000000000000',
    'erfc|f0010000000000000|f3ff0000000000000',
    'erfc|f8010000000000000|f3ff0000000000000',
    'erfc|f7fefffffffffffff|f0000000000000000',
    'erfc|fffefffffffffffff|f4000000000000000',
    'erfc|f3bc79ca10c924223|f3ff0000000000000',
    'erfc|fbbc79ca10c924223|f3ff0000000000000',
    'erfc|f3e45798ee2308c3a|f3feffffff9f12ae0',
    'erfc|f4480f0cf064dd592|f0000000000000000',
    'erfc|fc480f0cf064dd592|f4000000000000000',
    'erfc|f7e37e43c8800759c|f0000000000000000',
    'erfc|f400921fb54442d18|f3ee29d58448397ef',
    'erfc|f3ff921fb54442d18|f3f9af3e96ff0126b',
    'erfc|f3fe921fb54442d18|f3fd1116cf45a523c',
    'erfc|f401921fb54442d18|f3c276bb292719dc9',
    'erfc|f402921fb54442d18|f3169eff05444ac9d',
    'erfc|fc00921fb54442d18|f3ffffff6b153ddbe',
    'erfc|f4005bf0a8b145769|f3f1fb38b72f6d2b9',
    'erfc|f40862e42fefa39ef|f0000000000000000',
    'erfc|f40862e42fefa39f0|f0000000000000000',
    'erfc|f408633ce8fb9f87d|f0000000000000000',
    'erfc|f408633ce8fb9f87e|f0000000000000000',
    'erfc|fc087490a3d70a3d7|f4000000000000000',
    'erfc|fc08749999999999a|f4000000000000000',
    'erfc|f408fffffcb923a2a|f0000000000000000',
    'erfc|f4090000000000000|f0000000000000000',
    'erfc|fc090c80000000000|f4000000000000000',
    'erfc|fc090cb999999999a|f4000000000000000',
    'erfc|fc090cc0000000000|f4000000000000000',
    'erfc|fc090cc6666666666|f4000000000000000',
    'erfc|f3fefffffffffffff|f3fc4226162fbddd7',
    'erfc|f3ff0000000000001|f3fc4226162fbddd2',
    'erfc|fbfefffffffffffff|f3ffd7bb3d3a08445',
    'erfc|f3feb000000000000|f3fcdcb8cae2d747e',
    'erfc|f3fd0000000000000|f3fe728558ee694fc',
    'erfc|f3ff4000000000000|f3fb3bcd133aa0ffc',
    'erfc|f4006db6db6db6db7|f3f0bf37512335aed',
    'erfc|f4018000000000000|f3c78cf81557d20b7',
    'erfc|f403c000000000000|f0000000000000000',
    'erfc|f403a800000000000|f0043df6725a60cf5',
    'erfc|f403b333333333333|f0000000000000002',
    'erfc|f4037000000000000|f0fe61080de06bfb1',
    'erfc|f4038000000000000|f0ba82de1daeb9c47',
    'erfc|f4065600000000000|f0000000000000000',
    'erfc|f406573fae561f647|f0000000000000000',
    'erfc|f406573fae561f651|f0000000000000000',
    'erfc|f4065800000000000|f0000000000000000',
    'erfc|f4069000000000000|f0000000000000000',
    'erfc|f4069100000000000|f0000000000000000',
    'erfc|fc069100000000000|f4000000000000000',
    'erfc|fc069300000000000|f4000000000000000',
    'erfc|fc065500000000000|f4000000000000000',
    'erfc|fc066880000000000|f4000000000000000',
    'erfc|f0003986b3c0cf469|f3ff0000000000000',
    'erfc|f00045080ae75f218|f3ff0000000000000',
    'erfc|f8003986b3c0cf469|f3ff0000000000000',
    'erfc|f4340000000000000|f0000000000000000',
    'erfc|fc3e0000000000000|f4000000000000000',
    'erfc|f43e0000000000000|f0000000000000000',
    'erfc|f3fe6a0902de00d1b|f3fd44ee432c4e1e8',
    'erfc|f433fffffffffffff|f0000000000000000',
    'erfc|f4330000000000002|f0000000000000000',
    'erfc|fc1e65a0bc0000000|f4000000000000000',
    'erfc|fc019830ef274ac00|f4000000000000000',
    'erfc|f400906281070d630|f3ee459bb47d85241',
    'erfc|fc020938829283124|f4000000000000000',
    'erfc|fc03f76d3afa19753|f4000000000000000',
    'erfc|fc02fe0dbd1df4604|f4000000000000000',
    'erfc|fc039567e31c60184|f4000000000000000',
    'erfc|f40069c10286310c0|f3f10d3b49b9cf247',
    'erfc|f40321263a3d56a96|f222c57fdd8840743',
    'erfc|fc035507bb44da577|f4000000000000000',
    'erfc|fc0264bbf26728858|f4000000000000000',
    'erfc|f4027985ca8e0e478|f331c0df20682b32b',
    'erfc|f4043ca47f8efff98|f0000000000000000',
    'erfc|fc0368f1489010eb4|f4000000000000000',
    'erfc|fc02e4aa28ec76fca|f4000000000000000',
    'erfc|fc026de4f52ee8ec4|f4000000000000000',
    'erfc|f4032a29bea1d5bba|f204ed87740fb385c',
    'erfc|fc03dd7abfaa7b043|f4000000000000000',
    'erfc|f40388efa1b882d04|f0935a73e671ed8c1',
    'erfc|f40299599658cd448|f30e5427180568a86',
    'erfc|fc02bf6f5c8df224c|f4000000000000000',
    'erfc|fc013f0a135e830c8|f3fffffffffffe07d',
    'erfc|fc025abc0b071e1b6|f4000000000000000',
    'erfc|fc038da2ee2ebbdbb|f4000000000000000',
    'erfc|f403852a325967e64|f0a40d27d3e4215d2',
    'erfc|fc03aedf2a8663efa|f4000000000000000',
    'erfc|fbfb9296b5f7bb550|f3ff1c4d068f40834',
    'erfc|fbfe912e63a9690a0|f3ffbb70b829ca950',
    'erfc|f3fe3bffc6434abcc|f3fd87f0c3ccd680b',
    'erfc|fbfd8ee7a6f3d74e8|f3ff6b1639c44243a',
    'erfc|f3fe9ab0d037b6990|f3fd06cafeadf4e1e',
    'erfc|fbfa92c8afda13b40|f3ff0e31042378c2d',
    'erfc|fbfe25dca3dff1812|f3ff954159a522a26',
    'erfc|f3febda89ffaaa668|f3fcbf25f825e2d5e',
    'erfc|f3fce2c3cc620e738|f3fe7a4ba58ff59ee',
    'erfc|f3f9bce681a163d80|f3fef050db24717fc',
    'erfc|fbfd0881f77cc0338|f3ff48fd48e7c2fed',
    'erfc|fbfae7e93dd7328a0|f3ff112f2ff6e5fb2',
    'erfc|f3fd3e64234d86218|f3fe51fde0211c230',
    'erfc|f3fe1820c0ce6387a|f3fdc19d9c28228b4',
    'erfc|fbfeb27791b067044|f3ffc5170a6636c3d',
    'erfc|f3fd2bc91ad616278|f3fe5b930f9a369ca',
    'erfc|fbfdcf415956a552c|f3ff7a49d2119dc05',
    'erfc|fbfd0fac5e6602504|f3ff4ae07a31ea408',
    'erfc|fbfe8e9a20fb21768|f3ffbaa6519a72788',
    'erfc|f3fe812c77f6aa120|f3fd26451edc457e8',
    'erfc|f3fd6a6fff5e0f400|f3fe3bbe700a6a070',
    'erfc|f3fdc8e909471e564|f3fe0e5941cf2058d',
    'erfc|f3fd3b71335605a74|f3fe5380e6312711f',
    'erfc|fbfe528b9528c1f8c|f3ffa677eb8f1d2a2',
    'erfc|f3fbe14a53a5c3760|f3febc6d27a045963',
    'erfc|fbb8c7dd73c1faafd|f3ff0000000000000',
    'erfc|f3dd5f23e6de8195f|f3feffffffff39e3f',
    'erfc|f3c914457bcc5dc79|f3fefffffffffffff',
    'erfc|fbafbb468e47d5792|f3ff0000000000000',
    'erfc|f3df5f5bbec859fd7|f3fefffffffce711b',
    'erfc|fbb19590b43ca97e7|f3ff0000000000000',
    'erfc|fbf47c4478d655ee6|f3ff0035a2befe122',
    'erfc|f3da57b3dbc502d62|f3feffffffffe7c2c',
    'erfc|fbcc3050b977bc4d2|f3ff0000000000003',
    'erfc|f3f4dd0aa1680ec4a|f3feff796dd9fb0b5',
    'erfc|fbd6fa88b89d4e9a1|f3ff00000000011dc',
    'erfc|fbd806b2e8310d747|f3ff000000000250e',
    'erfc|fbdc9f35b979c5c9b|f3ff000000003a907',
    'erfc|f3b79ef6cc0c90f76|f3ff0000000000000',
    'erfc|f39a4e2b3af196243|f3ff0000000000000',
    'erfc|fbc8076e46f2b61c5|f3ff0000000000000',
    'erfc|f3dbdb4cfa46c8146|f3feffffffffbcf5c',
    'erfc|fbf3e5bec08655b81|f3ff002241ac9b9a1',
    'erfc|fbdcaff31288c9fc9|f3ff000000003cece',
    'erfc|f3d03545d3519a40e|f3fefffffffffffa9',
    'erfc|f3a853ed3df87444c|f3ff0000000000000',
    'erfc|f3f846722147d4f4a|f3fefa3ea14db3b52',
    'erfc|fbd238bbdab98f48e|f3ff00000000000b0',
    'erfc|fbaa4fd326fdd61f1|f3ff0000000000000',
    'erfc|f3f7e6473a0260705|f3fefbb69b91d24f0',
    'erfc|f4031df5aa71cd138|f22d21c9425de0a66',
    'erfc|f4024668ad69791c3|f364a2f752d525b0b',
    'erfc|f403b063dd8473bbf|f0000000000006ed3',
    'erfc|f4021ff996951f49a|f3861d92229c565c3',
    'erfc|f4033f7d4a7fffe3c|f1ba880b67765ce4e',
    'erfc|f40408f52b3178b12|f0000000000000000',
    'erfc|f4038d22b122b42ce|f080a6a1e931e220e',
    'erfc|f402d624e889ba0e6|f2c2d77656808fc4c',
    'erfc|f404264f4def429db|f0000000000000000',
    'erfc|f404306259cbcbb37|f0000000000000000',
    'erfc|f40100e6f266be209|f3e4d7937ef971a29',
    'erfc|f4032cfe3ba555ed2|f1fb4c985e334fff4',
    'erfc|f403ab46ad4fde3a4|f000000c000aee2a7',
    'erfc|f40348ad022ce3e04|f199034af9b1b7cfc',
    'erfc|f40394a0f62dac020|f05ec9fad4124dd9b',
    'erfc|f40321967661a14e5|f2215021c2c63dee2',
    'erfc|f40327931d7738a0e|f20d898ad53d3ed6b',
    'erfc|f40405ffdd150a8e4|f0000000000000000',
    'erfc|f4028b4e15a1a1ebc|f31e4dae4eb14595e',
    'erfc|f400e17a54115d89e|f3e7be9641cdfed2f',
    'erfc|f403f70ff69db4612|f0000000000000000',
    'erfc|f403c9e843ef5ba41|f0000000000000000',
    'erfc|f402dec9f774c32a5|f2b73a985919ce990',
    'erfc|f40394c3a015809c7|f05e2a625dbb2eafa',
    'erfc|f4001213cf8651446|f3f642810dbbfbb64',
    'gamma|f0000000000000000|!ValueError:math domain error',
    'gamma|f8000000000000000|!ValueError:math domain error',
    'gamma|f7ff0000000000000|f7ff0000000000000',
    'gamma|ffff0000000000000|!ValueError:math domain error',
    'gamma|nan|nan',
    'gamma|f3ff0000000000000|f3ff0000000000000',
    'gamma|fbff0000000000000|!ValueError:math domain error',
    'gamma|f3fe0000000000000|f3ffc5bf891b4ef6a',
    'gamma|fbfe0000000000000|fc00c5bf891b4ef6b',
    'gamma|f4000000000000000|f3ff0000000000000',
    'gamma|fc000000000000000|!ValueError:math domain error',
    'gamma|f3ff8000000000000|f3fec5bf891b4ef6b',
    'gamma|fbff8000000000000|f4002e7fb0bcdf4f1',
    'gamma|f4008000000000000|f4000000000000000',
    'gamma|fc008000000000000|!ValueError:math domain error',
    'gamma|f4024000000000000|f4116260000000000',
    'gamma|f4059000000000000|f605166c698cf183b',
    'gamma|f408f400000000000|!OverflowError:math range error',
    'gamma|f0000000000000001|!OverflowError:math range error',
    'gamma|f8000000000000001|!OverflowError:math range error',
    'gamma|f0010000000000000|f7fd0000000000000',
    'gamma|f8010000000000000|fffd0000000000000',
    'gamma|f7fefffffffffffff|!OverflowError:math range error',
    'gamma|fffefffffffffffff|!ValueError:math domain error',
    'gamma|f3bc79ca10c924223|f4415af1d78b58c41',
    'gamma|fbbc79ca10c924223|fc415af1d78b58c40',
    'gamma|f3e45798ee2308c3a|f4197d783fdb0ee61',
    'gamma|f4480f0cf064dd592|!OverflowError:math range error',
    'gamma|fc480f0cf064dd592|!ValueError:math domain error',
    'gamma|f7e37e43c8800759c|!OverflowError:math range error',
    'gamma|f400921fb54442d18|f40024de6c277faa2',
    'gamma|f3ff921fb54442d18|f3fec7f798d69219b',
    'gamma|f3fe921fb54442d18|f3ff2e58d771c5587',
    'gamma|f401921fb54442d18|f40687df4a8f6b811',
    'gamma|f402921fb54442d18|f41a33dec2fd3da13',
    'gamma|fc00921fb54442d18|f3ff0404ba6218e41',
    'gamma|f4005bf0a8b145769|f3ff9145998011563',
    'gamma|f40862e42fefa39ef|!OverflowError:math range error',
    'gamma|f40862e42fefa39f0|!OverflowError:math range error',
    'gamma|f408633ce8fb9f87d|!OverflowError:math range error',
    'gamma|f408633ce8fb9f87e|!OverflowError:math range error',
    'gamma|fc087490a3d70a3d7|f0000000000000000',
    'gamma|fc08749999999999a|f0000000000000000',
    'gamma|f408fffffcb923a2a|!OverflowError:math range error',
    'gamma|f4090000000000000|!OverflowError:math range error',
    'gamma|fc090c80000000000|!ValueError:math domain error',
    'gamma|fc090cb999999999a|f8000000000000000',
    'gamma|fc090cc0000000000|!ValueError:math domain error',
    'gamma|fc090cc6666666666|f0000000000000000',
    'gamma|f3fefffffffffffff|f3ff0000000000000',
    'gamma|f3ff0000000000001|f3ff0000000000000',
    'gamma|fbfefffffffffffff|fc340000000000000',
    'gamma|f3feb000000000000|f3ff1e5583644cac8',
    'gamma|f3fd0000000000000|f400d013fc47eeeeb',
    'gamma|f3ff4000000000000|f3fed013fc47eeeec',
    'gamma|f4006db6db6db6db7|f3ffc29c826fe3f77',
    'gamma|f4018000000000000|f405e000000000000',
    'gamma|f403c000000000000|f45c19787e5d9f316',
    'gamma|f403a800000000000|f455047034f66ec7f',
    'gamma|f403b333333333333|f458417e09416e329',
    'gamma|f4037000000000000|f444e77526159f06c',
    'gamma|f4038000000000000|f4495e5c335f8a4cc',
    'gamma|f4065600000000000|f7fa4ab7864418638',
    'gamma|f406573fae561f647|f7feffffffffffe51',
    'gamma|f406573fae561f651|!OverflowError:math range error',
    'gamma|f4065800000000000|!OverflowError:math range error',
    'gamma|f4069000000000000|!OverflowError:math range error',
    'gamma|f4069100000000000|!OverflowError:math range error',
    'gamma|fc069100000000000|f8000000000000000',
    'gamma|fc069300000000000|f0000000000000000',
    'gamma|fc065500000000000|f8017d2374dfcda79',
    'gamma|fc066880000000000|f8000000000000000',
    'gamma|f0003986b3c0cf469|!OverflowError:math range error',
    'gamma|f00045080ae75f218|f7fedaaeb3488f909',
    'gamma|f8003986b3c0cf469|!OverflowError:math range error',
    'gamma|f4340000000000000|!OverflowError:math range error',
    'gamma|fc3e0000000000000|!ValueError:math domain error',
    'gamma|f43e0000000000000|!OverflowError:math range error',
    'gamma|f3fe6a0902de00d1b|f3ff4975a4db746de',
    'gamma|f433fffffffffffff|!OverflowError:math range error',
    'gamma|f4330000000000002|!OverflowError:math range error',
    'gamma|fc1e65a0bc0000000|!ValueError:math domain error',
    'gamma|fc064f29e6c8037e2|f0172cd1df9cff39f',
    'gamma|f404fa2c0868bacb4|f51c8e7f9ff99006c',
    'gamma|fc05e2ad9e27b67e4|f967af11c96c4cfe8',
    'gamma|f4061c8f82cddd800|f7291d42488e53f03',
    'gamma|fc0481542972db3fa|fb35b6560dfda969d',
    'gamma|f4058986d73991ad0|f5fa51cd8a551e890',
    'gamma|fc02e2f2fd8a00280|f3d9cbd111dc6b4b8',
    'gamma|f404c9fe3b84ea0ec|f4f91302b62e6f5fe',
    'gamma|fc03b4dcea5a2bcb0|f3a246bb902eeb5f1',
    'gamma|f405bb34bba7b0ce4|f64d8a6366d764f21',
    'gamma|f4059cfc346c0abec|f61aabe99b7c2e775',
    'gamma|fc044486bad87ef30|fb5e692e88429689a',
    'gamma|fc0223747e2410750|f3ef561b2794c5bec',
    'gamma|fc063e700b057f0a1|f055494bd47114f15',
    'gamma|fc0549becd232d10c|fa664c687cdb80324',
    'gamma|f403d29ff55258810|f461aae4e576b36cd',
    'gamma|f4054bb8520079f70|f5960e588fdfc420a',
    'gamma|fc03773f3c7a697e8|f3b41b23e0fc34456',
    'gamma|f4060adf14b3697f0|f6ea4558006a702a2',
    'gamma|f4035805e68696ca0|f43e34f629771e1ad',
    'gamma|f4030d8f568a03378|f42a8d5e6743c1b88',
    'gamma|fc0407098b0a3efc8|fb87fcd3c6ad5734a',
    'gamma|fc02c05e0324a4cd0|fbe10a806ffb6c5b4',
    'gamma|f4020bb24350362a0|f40c4bed70c595650',
    'gamma|fc063ea959bf40f4f|f05412c8d3645165d',
    'gamma|f403c603625f29254|f45dea4c9ff12cc2e',
    'gamma|f401209cee6f077c0|f40279344cc040280',
    'gamma|fc02fc62a1667bcd8|f3d64dc4c36578451',
    'gamma|f4041ebca7ffa8208|f48314a2ed88c8352',
    'gamma|f403d9b73ea309e48|f463d9d3e92cde26e',
    'gamma|f40403e698a958b8a|f472118a5b859d220',
    'gamma|fc041d27ef2ac4390|f37877c646e4882c3',
    'gamma|f40422d051b37b7b0|f485ab071c67da5e8',
    'gamma|fc033041dc434c096|f3cc1917a4e42d21d',
    'gamma|fc01490ca17d97610|f3fa8761bb295dc1a',
    'gamma|f4039c895657e9c60|f45197b46bc78edb5',
    'gamma|fc0326383ad3c7435|fbca81cdb0b49701b',
    'gamma|f4030ca67bace5bd6|f42a5309d6b861250',
    'gamma|fc0409440e1f6458c|f386281cfd5066ce4',
    'gamma|f40434f3baa7a8928|f491763d815cc1d2c',
    'gamma|f403193ab25f72432|f42d835efb333b5d6',
    'gamma|f40437c96a1b54da6|f493547602676b347',
    'gamma|fc02bc6d97ac407a4|f3de36ca119b870b6',
    'gamma|fc024930898b64304|fbea2c4ea440b20c9',
    'gamma|fbfc8f89c26ae2300|fc017c23cac73960c',
    'gamma|f4011b1ced18e9d30|f4024f018fd14ec6b',
    'gamma|fc043f1824fa587b4|f3638917cad45bab8',
    'gamma|fc0357870a2c6cbb3|f3bd120645df0736d',
    'gamma|fc0275a55afbc13b8|f3e52acfece640816',
    'gamma|fc03759c7dfcbbf54|f3b4b24d009dd513b',
    'gamma|fbfea5746f9b87c0c|fc019685011cd0ec7',
    'gamma|fbfd324aaaa4c0e9c|fc0115708933a63bc',
    'gamma|fbfc0c72afbbc2a68|fc020b543fee2bc7e',
    'gamma|fbfe00c03a7aa7702|fc00c5ba6f7f5d316',
    'gamma|f3fdb86fb5db90f4c|f40007ae013c2f864',
    'gamma|f3fedd51d67546b4e|f3ff0b3fa2005e74e',
    'gamma|fbfdbb70fabb8befc|fc00d01d894315cd1',
    'gamma|f3fc57f0615aa14e8|f401616577f8be18a',
    'gamma|fbfeee60fa1b2b5b0|fc03d872910d3b251',
    'gamma|f3fda3332f2894ea8|f4001546755c7a78a',
    'gamma|f3fcc421fa8df6de8|f40108a73ce2dba9b',
    'gamma|f3fd612a406479008|f4004aef610278918',
    'gamma|fbfecde9c8d5628c0|fc0259430d78152d7',
    'gamma|f3fde5317264c7a68|f3ffde83d5cc6cb49',
    'gamma|f3fe69c0c9e2c26c2|f3ff49ad78201529b',
    'gamma|f3fd4de6233cf5124|f4005ee2a505516df',
    'gamma|f3fdcbf910bc6071c|f3fff8c0f035c6959',
    'gamma|f3fef07befa786e48|f3ff04b79b547de67',
    'gamma|f3fde3d6b63da46bc|f3ffdfd8f3b2083e8',
    'gamma|f3fd0f7ae4584742c|f400b42c501307a44',
    'gamma|f3fe424c76826b05c|f3ff6cdca6cb3779e',
    'gamma|f3fee791cd9e3c6cc|f3ff07a7667855d66',
    'gamma|f3fef4fd7fda3c4d6|f3ff034c04d34a63c',
    'gamma|f3fe6c84b8924819e|f3ff478ee89232902',
    'gamma|fbfed600543bf615c|fc02977a5e6c7b4b0',
    'gamma|fb9e8c018a178ce75|fc5f4afc20a14ce61',
    'gamma|fbbf84d2dea0abbf7|fc3e511949f6a5fbe',
    'gamma|fbd1e17c855156979|fc2c103942cafe4d7',
    'gamma|fbf40b4c7cf4f1c8f|fc09ea8087b8475b7',
    'gamma|f3ad769af8ca563cd|f4505de4bfe645472',
    'gamma|fbe0119e0cc943a2e|fc1ddf08ad39b4a3c',
    'gamma|f3aa6d3790f2b8755|f45366e350a0fe4db',
    'gamma|f3d92aab78fa49a17|f424b6da3e9107c7b',
    'gamma|fbe315ffda0561746|fc1ad77ba5c75e7cd',
    'gamma|f3f6fd1fc199a6d80|f40700df6a046c55a',
    'gamma|fb9f4649556412456|fc5e91b55765f5520',
    'gamma|f3e43dac6c5b67095|f4199c998546b0387',
    'gamma|f3d73d0c43cb77a85|f4269d69f2b79184e',
    'gamma|fbbc1043645603f55|fc41e16a9abe37129',
    'gamma|f3f48a5c48f2315df|f4094c38ca447a7c7',
    'gamma|f3f624bf94695127b|f407bf277b8bde7fe',
    'gamma|f3e5a82244694691b|f4183508d59806799',
    'gamma|fba037fbcb6e40965|fc5da41feb4c97f5b',
    'gamma|fba4e00726a0f36ac|fc59110cffb3f365b',
    'gamma|f3a0e244e3fff90b2|f45d0fc828c722156',
    'gamma|f3f47336d61a80352|f40960f22076ce925',
    'gamma|f39b09bc8f99c2c90|f462ed3d88572f169',
    'gamma|f3e96fc52791be187|f41464657e610c091',
    'gamma|f3a2c8dff95e54116|f45b1ee35e964fec9',
    'gamma|f39f743c648780f30|f45e601eebaf00dbd',
    'gamma|f4042f304285677cb|f48db5a2ca56fa420',
    'gamma|f40439a43632315a4|f4948d0b11ae81a72',
    'gamma|f401628889a568a20|f404be62d37b627ac',
    'gamma|f4015b9efbc4dc84e|f40477363ff551e9d',
    'gamma|f403d5974c7ea334a|f4628ddaa5fba9828',
    'gamma|f403bad403347ca00|f45a826cbdcb2d446',
    'gamma|f4042de04c5bbdeae|f48ce35ee35b81b63',
    'gamma|f4015829af45ecd76|f4045849652458fdc',
    'gamma|f4028a14c2f0d5dae|f4194a1e9365ed7e3',
    'gamma|f4030d9bb3ae142c4|f42a90bc1062a964e',
    'gamma|f40398bd792be3805|f4507b50c96d4cb2a',
    'gamma|f403fc5b3f053a7ce|f46e71e6dcf4dc414',
    'gamma|f4032801c573a4833|f431552bceca9dca4',
    'gamma|f401d79466c921d51|f4096a8ea7be9731e',
    'gamma|f4040656a3b844dc0|f47389bca0bca1861',
    'gamma|f4035d3879235d4ed|f43fa064264e74f6d',
    'gamma|f40406042aa51cb68|f4735654748fef155',
    'gamma|f4038306ea5cf59a6|f44a3e9307622ad08',
    'gamma|f40325bedd00a4fc1|f430c5c10bf75bb41',
    'gamma|f403a0b497f59ecdf|f452d99e4797e5687',
    'gamma|f402054b7e1855bc6|f40bb87eecb67c32a',
    'gamma|f40371f93d43cfb54|f44565f8c5d33a5d1',
    'gamma|f401221f016882f88|f40285cd587e3d931',
    'gamma|f403f6361f76c339d|f46c8b4df75e3dc11',
    'gamma|f403ee1846d44c693|f46a16a4c463bdcc5',
    'lgamma|f0000000000000000|!ValueError:math domain error',
    'lgamma|f8000000000000000|!ValueError:math domain error',
    'lgamma|f7ff0000000000000|f7ff0000000000000',
    'lgamma|ffff0000000000000|f7ff0000000000000',
    'lgamma|nan|nan',
    'lgamma|f3ff0000000000000|f0000000000000000',
    'lgamma|fbff0000000000000|!ValueError:math domain error',
    'lgamma|f3fe0000000000000|f3fe250d048e7a1c0',
    'lgamma|fbfe0000000000000|f3ff43f89a3f0edd4',
    'lgamma|f4000000000000000|f0000000000000000',
    'lgamma|fc000000000000000|!ValueError:math domain error',
    'lgamma|f3ff8000000000000|fbfbeeb95b094c1a0',
    'lgamma|fbff8000000000000|f3feb858151820f88',
    'lgamma|f4008000000000000|f3fe62e42fefa39ec',
    'lgamma|fc008000000000000|!ValueError:math domain error',
    'lgamma|f4024000000000000|f40299a8921a7f7ce',
    'lgamma|f4059000000000000|f40767225b4879462',
    'lgamma|f408f400000000000|f40b711386da7cab6',
    'lgamma|f0000000000000001|f40874385446d71c3',
    'lgamma|f8000000000000001|f40874385446d71c3',
    'lgamma|f0010000000000000|f4086232bdd7abcd2',
    'lgamma|f8010000000000000|f4086232bdd7abcd2',
    'lgamma|f7fefffffffffffff|!OverflowError:math range error',
    'lgamma|fffefffffffffffff|!ValueError:math domain error',
    'lgamma|f3bc79ca10c924223|f4047069e2aa2aa5b',
    'lgamma|fbbc79ca10c924223|f4047069e2aa2aa5b',
    'lgamma|f3e45798ee2308c3a|f40326bb1bb9c8a88',
    'lgamma|f4480f0cf064dd592|f44da49c2d568d5d1',
    'lgamma|fc480f0cf064dd592|!ValueError:math domain error',
    'lgamma|f7e37e43c8800759c|f7ed017f38e7a1ab5',
    'lgamma|f400921fb54442d18|f3fea7c795ea35df0',
    'lgamma|f3ff921fb54442d18|fbfbdabdf1a1d1030',
    'lgamma|f3fe921fb54442d18|f3fc54c87f5de5782',
    'lgamma|f401921fb54442d18|f40151c74a1cd498a',
    'lgamma|f402921fb54442d18|f4032e643f73cda89',
    'lgamma|fc00921fb54442d18|f3f8fe5e672b27800',
    'lgamma|f4005bf0a8b145769|f3fdcc3fb2e7ae798',
    'lgamma|f40862e42fefa39ef|f40aed718ac7f2970',
    'lgamma|f40862e42fefa39f0|f40aed718ac7f2971',
    'lgamma|f408633ce8fb9f87d|f40aee03271bbdcfe',
    'lgamma|f408633ce8fb9f87e|f40aee03271bbdd00',
    'lgamma|fc087490a3d70a3d7|fc0b058fd17fccca7',
    'lgamma|fc08749999999999a|fc0b059d7fcb1ba32',
    'lgamma|f408fffffcb923a2a|f40b7b7479bb84717',
    'lgamma|f4090000000000000|f40b7b747c92489ca',
    'lgamma|fc090c80000000000|!ValueError:math domain error',
    'lgamma|fc090cb999999999a|fc0b91df93ab099a9',
    'lgamma|fc090cc0000000000|!ValueError:math domain error',
    'lgamma|fc090cc6666666666|fc0b91f5ea2095ffb',
    'lgamma|f3fefffffffffffff|f3cb0000000000000',
    'lgamma|f3ff0000000000001|fbcb8000000000000',
    'lgamma|fbfefffffffffffff|f40425e4f7b2737fa',
    'lgamma|f3feb000000000000|f3fbcaad437bcdf08',
    'lgamma|f3fd0000000000000|f3ff49bbd81c16efa',
    'lgamma|f3ff4000000000000|fbfb92857d38caf20',
    'lgamma|f4006db6db6db6db7|f3fe217fc0dc7b1ac',
    'lgamma|f4018000000000000|f401326643c4479ca',
    'lgamma|f403c000000000000|f405023aeb67e4fef',
    'lgamma|f403a800000000000|f404dd05d42c85f4c',
    'lgamma|f403b333333333333|f404ef57d97ec3ca6',
    'lgamma|f4037000000000000|f40483c4faba84f05',
    'lgamma|f4038000000000000|f4049cda78b856a45',
    'lgamma|f4065600000000000|f40861495a1a8a1d5',
    'lgamma|f406573fae561f647|f40862e42fefa39ee',
    'lgamma|f406573fae561f651|f40862e42fefa39fb',
    'lgamma|f4065800000000000|f40863db7c229538b',
    'lgamma|f4069000000000000|f408acf7827e2ba8f',
    'lgamma|f4069100000000000|f408ae4a85a50510f',
    'lgamma|fc069100000000000|fc08b05e803789cd3',
    'lgamma|fc069300000000000|fc08b305a452ca0fb',
    'lgamma|fc065500000000000|fc0861ffcca844ad9',
    'lgamma|fc066880000000000|fc087b07283ea1757',
    'lgamma|f0003986b3c0cf469|f40862f1d6695e8ec',
    'lgamma|f00045080ae75f218|f40862da80194caa3',
    'lgamma|f8003986b3c0cf469|f40862f1d6695e8ec',
    'lgamma|f4340000000000000|f4391de4f7b2737fa',
    'lgamma|fc3e0000000000000|!ValueError:math domain error',
    'lgamma|f43e0000000000000|f44355589f2fe5107',
    'lgamma|f3fe6a0902de00d1b|f3fd0254ac85fb82d',
    'lgamma|f433fffffffffffff|f4391de4f7b2737f9',
    'lgamma|f4330000000000002|f438185966f2b4f15',
    'lgamma|fc1e65a0bc0000000|!ValueError:math domain error',
    'lgamma|f4ae5e398d4d054cc|f4b54a0423a239829',
    'lgamma|f680e1bb32a40c7c9|f689a1b1c692ee746',
    'lgamma|f796a78d16c11da1f|f7a007462eca6c162',
    'lgamma|f3372cba52371f686|f40614efd32b26aef',
    'lgamma|fe3578f5c11cbd690|!ValueError:math domain error',
    'lgamma|ff40ffcf9f3b56a81|!ValueError:math domain error',
    'lgamma|f976d0c476a10c1b0|f407c14193bbd1c36',
    'lgamma|fc1352722149d3530|fc1715fe67e73c9d8',
    'lgamma|f95e2b3cf18741ac4|f407d254fd5498c57',
    'lgamma|f9c80a4d08f2014f0|f40788f999b93079c',
    'lgamma|f67d7550c6c178716|f68641fd07cf0c1d0',
    'lgamma|f9c54827b08321d1b|f4078ad87834a6274',
    'lgamma|f390a80be04a248cd|f40531bd1a8eebe82',
    'lgamma|f80c591c3aa6ae737|f4085e3c8ef78293e',
    'lgamma|fdfa0a37bdd76c491|!ValueError:math domain error',
    'lgamma|fd3ca89f9b05599ac|!ValueError:math domain error',
    'lgamma|fea61d035d55c2210|!ValueError:math domain error',
    'lgamma|fab3f058cf9c37410|f406caecefb3923e9',
    'lgamma|f16b449ac5067f1fa|f407c93d5d8fb7f88',
    'lgamma|f63848d5b17d01140|f640f9a62a28facf3',
    'lgamma|f76b4509326ffabf8|f77480fcb15715d97',
    'lgamma|f01344a3d5037b51e|f4085bd7534f94d9d',
    'lgamma|f01d38f7e594f5384|f4085864c8a24dd9a',
    'lgamma|f9b137a125b729966|f40798c29c67af9e9',
    'lgamma|f7a9bb538dbdd4f99|f7b31949a2a98baa9',
    'lgamma|fc019682f3655ee00|fc017f5b7bc661742',
    'lgamma|fc031d128786eb890|fc0410dde9ea9a89b',
    'lgamma|fc062f1b63d806660|fc0831d444dece251',
    'lgamma|fc0641e3a3c67b049|fc0848b170823f1b2',
    'lgamma|f40516ecedc08e8e6|f406c21a7dfa1cea5',
    'lgamma|f40324ccd65fa2028|f40412ee4c8fe6d3f',
    'lgamma|fc05007d848c0f288|fc06971c4180d839e',
    'lgamma|fc05235db3b886741|fc06e1688f48a1a00',
    'lgamma|f403d86d06901a748|f40516a28879d9043',
    'lgamma|fc03de074fa7ca980|fc05207948b092ce8',
    'lgamma|f40226b386e6eca90|f40261c62c3bfa0a8',
    'lgamma|fc06084ede4e6b6c3|fc08015debc6b04cf',
    'lgamma|f4054f6a9089804ae|f4071e3f5e0cb4a00',
    'lgamma|fc04daa21afbc3ee2|fc06712ab1568d8ba',
    'lgamma|f4044d333ddc551dc|f405c2ed541e4dccb',
    'lgamma|fc03f64496f920930|fc0538f84a74d4efe',
    'lgamma|fc064e0b84796273b|fc0857c06c65dacad',
    'lgamma|fc060cc9f415cd71a|fc080734c35344a89',
    'lgamma|fc047821a6f983d5a|fc060983ad395410f',
    'lgamma|f406358e68b39c8e4|f40838015bb4c6a53',
    'lgamma|fc02a21b3af864190|fc033fee983f7f648',
    'lgamma|fc00adc92d944cc40|fbff02aede1631198',
    'lgamma|fc04c7b17615d261c|fc0659f43d77a8ca1',
    'lgamma|f4039d826b220f1e0|f404cbffe08ee3465',
    'lgamma|f4056535403f00678|f4073684c24a0985e',
    'lgamma|fc01f4a2a722c1940|fc020e41fee9525ad',
    'lgamma|f4038b9c292ce8f44|f404af44d8fbc054f',
    'lgamma|fc01ccc7b253c3450|fc01d02e396efadb0',
    'lgamma|fc03a9c17ff460458|fc04f07e04b52cc89',
    'lgamma|f402016aa7834a210|f40213aa2b6ddf923',
    'lgamma|fbfc3ec8d332b4100|f3fff8b8d53472017',
    'lgamma|f401341d05fb6b1a0|f400737b223027ad3',
    'lgamma|f40215ebae4eb7b40|f4023df5b8f108d5e',
    'lgamma|f4033e9190a63fa70|f40438984070e5fe0',
    'lgamma|f404164a54314cbe2|f4055f4c8d11f2e2a',
    'lgamma|fc0439100c38c9b39|fc05a44a3be12537b',
    'lgamma|f4025f0601b7ba728|f402e10bc9ee65c8a',
    'lgamma|f40411c24a34766e4|f405574f205cadf42',
    'lgamma|fc033312436a45830|fc043197f88e4d2ef',
    'lgamma|f40173051feca4da8|f4011c7ee86e25e20',
    'lgamma|f40404b17cd885f4e|f405407c948a60681',
    'lgamma|fc03425b3cce1a816|fc0446a3050e488c7',
    'lgamma|f402ff7aaec35a9e0|f403bdacbd009ed7e',
    'lgamma|f40346161a0ece928|f40443c9d1fe1a9ed',
    'lgamma|f4034e3e9c8fa701a|f4045009401e8b80f',
    'lgamma|fc0051cea0ab5b7d0|fbfbd38e9a1572540',
    'lgamma|fc0131d436730b558|fc00698aeaab73c86',
    'lgamma|fc024316e6c464820|fc029f523797b3f9b',
    'lgamma|f4038c62b6f789fa8|f404b08163e9599fa',
    'lgamma|f400f65bb5bacb4a0|f3ffb2acf88e54f74',
    'lgamma|f3fb9b629a1895ce0|f4001fc4568b2a029',
    'lgamma|fbfc82a4828001008|f3ffcefa1c78b5773',
    'lgamma|fbfd981b6a5ae6164|f3ff50e109b6d5ba0',
    'lgamma|f3fdb77f66ee95938|f3fe7321cc6d00c84',
    'lgamma|fbfd56e19abba3a04|f3ff663434451f1df',
    'lgamma|fbfe105d58b98d122|f3ff44d81c36aedfa',
    'lgamma|f3fe2cf4887dea4fa|f3fdab5031698516d',
    'lgamma|fbfe125eb9bad0148|f3ff451cfccc3d525',
    'lgamma|fbfb75485e5ae8a50|f4003a4399c96b7da',
    'lgamma|fbfe0fca38cc055da|f3ff44c60d4ca69a4',
    'lgamma|fbfe6d0b527e3864e|f3ff7b09a2d7b208d',
    'lgamma|f3feb70f825d7db2e|f3fb9a7118ee94828',
    'lgamma|fbfe8f92e2cf22cf6|f3ffac54401fbcec2',
    'lgamma|fbfee8ecf06d16c58|f4008f87e097505c0',
    'lgamma|fbfe07669254fc90e|f3ff4413419cd55c0',
    'lgamma|fbfe3dc34d9a3650a|f3ff5400cee0a4f8c',
    'lgamma|f3fdc25593efe6628|f3fe66844711a63ee',
    'lgamma|fbfe61e6046973bd6|f3ff6f4df49b99637',
    'lgamma|f3fe2cea6c86c7e48|f3fdab7041c45a7ac',
    'lgamma|f3feca516fe45cf4e|f3fb1ef5805e3c554',
    'lgamma|fbfc5b1188d492a48|f3ffe6140ae216349',
    'lgamma|fbfc2460ef9d017c8|f40006050f861e4f5',
    'lgamma|f3fdce7dfc2916974|f3fe58c8732bf469e',
    'lgamma|f3fcb083104a2b410|f3ff776b3fc0985ce',
    'lgamma|fbfca35e893f16298|f3ffbe182b0bcfb06',
    'lgamma|fba2567d08401041e|f40500afbf19ab98b',
    'lgamma|f3f47820a6be3e47d|f401cf5338c889b69',
    'lgamma|f3f4298e82f3fd40e|f401de53cb26c6109',
    'lgamma|f39ae3693b88d122e|f405157d1b872fa38',
    'lgamma|fbf7e1914b8964921|f4013ab9ddcf7f3e0',
    'lgamma|fbd36e76f681f058c|f403e23c6bbeede99',
    'lgamma|fbe5df5241c797bc4|f40316506aaaf38ed',
    'lgamma|fba48c25dbd7c7b29|f404f51e46b2eabdc',
    'lgamma|f3b234ac623ff9779|f404a97b581efb7d9',
    'lgamma|f3e763d24addf2ed7|f40304e6868ba2c11',
    'lgamma|f3b213063ff8a04e0|f404aa67bb6ff3f07',
    'lgamma|fbcd122c5da5ca16c|f40414b5d03a65e83',
    'lgamma|f3ca8adab9b2fc588|f404226d7ced355b2',
    'lgamma|f3c2d7f16783a72a6|f4044d5cc4d119741',
    'lgamma|f3f16639825cbf062|f4022bc6e378de160',
    'lgamma|fbbf1866863b612b4|f4046229bc0004a45',
    'lgamma|fbb8f2c16b5c19589|f404845f4140d4cf2',
    'lgamma|fbd6534be75ce9d31|f403c23288ccc6491',
    'lgamma|f3f97a4f9f53ce8a0|f400e0b2912f4496c',
    'lgamma|f3cb2f21c2781b2ab|f4041eff4f42b5d3e',
    'lgamma|f3edf34a76af51992|f40279e0537d938bd',
    'lgamma|fbda296c83297e203|f40397f18515d8928',
    'lgamma|f3bfc2167a9bbfd11|f4045e60926ff046c',
    'lgamma|fbe4266d3823dd474|f4032933b28f54ccb',
    'lgamma|f3baf49c6cf8e647b|f404794084e4df4ab',
    'lgamma|f403f1c6504f0825e|f4052c266ce5921f0',
    'lgamma|f403c78ed7e37a95d|f40508822f29a2db6',
    'lgamma|f403f80bf251b8334|f40531865ceb93d4c',
    'lgamma|f402c1fbfe843042e|f4036b6b6105cd521',
    'lgamma|f4013428a1238546b|f400739d1f1767a6d',
    'lgamma|f3ff9014dc7bc4fdc|fbfbddeab7eb18cf0',
    'lgamma|f40262de715327455|f402ea19b314735e1',
    'lgamma|f402afcceb3fe7011|f40353e7c2f8b7f7c',
    'lgamma|f4020bbd4c9963e50|f40228bff4a57966b',
    'lgamma|f403df14057d70814|f4051c3f9a11f2912',
    'lgamma|f403a707b5dfeccd8|f404db717d847ac44',
    'lgamma|f403c23c8f02329af|f4050415ae994f8ad',
    'lgamma|f403243e6601bdc5c|f40412214de618650',
    'lgamma|f402af034aff58e6b|f40352e54ce68c8ee',
    'lgamma|f403910c756f81af4|f404b7f4ab9bd35ed',
    'lgamma|f403faeadccccff44|f40533fdd77ee8b10',
    'lgamma|f4042a96c3c14f4ee|f405838a87273293a',
    'lgamma|f4040b82ab71e4cf8|f4054c5aa15af7ed5',
    'lgamma|f3ff642ca69222f06|fbfbe796e7d9048e0',
    'lgamma|f401e781be8c5be7c|f401f0e02db403278',
    'lgamma|f4030235bd4a5c1d7|f403c474a08f90afa',
    'lgamma|f402026e39c1d4ed8|f40215b770f2cc1f9',
    'lgamma|f4035f03c5a360aae|f4046987c4faf3b28',
    'lgamma|f402863bec42780f8|f4031fad51d501fb0',
    'lgamma|f4029eb2e04f19965|f4033e272ac90cac2',
    'cbrt|f0000000000000000|f0000000000000000',
    'cbrt|f8000000000000000|f8000000000000000',
    'cbrt|f7ff0000000000000|f7ff0000000000000',
    'cbrt|ffff0000000000000|ffff0000000000000',
    'cbrt|nan|nan',
    'cbrt|f3ff0000000000000|f3ff0000000000000',
    'cbrt|fbff0000000000000|fbff0000000000000',
    'cbrt|f3fe0000000000000|f3fe965fea53d6e3d',
    'cbrt|fbfe0000000000000|fbfe965fea53d6e3d',
    'cbrt|f4000000000000000|f3ff428a2f98d728c',
    'cbrt|fc000000000000000|fbff428a2f98d728c',
    'cbrt|f3ff8000000000000|f3ff250bfe1b082f4',
    'cbrt|fbff8000000000000|fbff250bfe1b082f4',
    'cbrt|f4008000000000000|f3ff7137449123ef6',
    'cbrt|fc008000000000000|fbff7137449123ef6',
    'cbrt|f4024000000000000|f40013c484138704e',
    'cbrt|f4059000000000000|f401290fca9c761f7',
    'cbrt|f408f400000000000|f4024000000000000',
    'cbrt|f0000000000000001|f298fffffffffffff',
    'cbrt|f8000000000000001|fa98fffffffffffff',
    'cbrt|f0010000000000000|f2aa428a2f98d728b',
    'cbrt|f8010000000000000|faaa428a2f98d728b',
    'cbrt|f7fefffffffffffff|f554428a2f98d728b',
    'cbrt|fffefffffffffffff|fd54428a2f98d728b',
    'cbrt|f3bc79ca10c924223|f3e8cea94cb5c6ff1',
    'cbrt|fbbc79ca10c924223|fbe8cea94cb5c6ff1',
    'cbrt|f3e45798ee2308c3a|f3f61a62d511f2b53',
    'cbrt|f4480f0cf064dd592|f41748bd9ae67b4b9',
    'cbrt|fc480f0cf064dd592|fc1748bd9ae67b4b9',
    'cbrt|f7e37e43c8800759c|f54b249ad2594c37d',
    'cbrt|f400921fb54442d18|f3ff76ef7e73104b7',
    'cbrt|f3ff921fb54442d18|f3ff2996264e0e3fd',
    'cbrt|f3fe921fb54442d18|f3fed8639fdcb60e9',
    'cbrt|f401921fb54442d18|f3ffd8639fdcb60e9',
    'cbrt|f402921fb54442d18|f4002996264e0e3fd',
    'cbrt|fc00921fb54442d18|fbff76ef7e73104b7',
    'cbrt|f4005bf0a8b145769|f3ff6546db1ba2d15',
    'cbrt|f40862e42fefa39ef|f4021d725ed9a197e',
    'cbrt|f40862e42fefa39f0|f4021d725ed9a1980',
    'cbrt|f408633ce8fb9f87d|f4021d8a266659817',
    'cbrt|f408633ce8fb9f87e|f4021d8a266659817',
    'cbrt|fc087490a3d70a3d7|fc02221bcfc0b4e20',
    'cbrt|fc08749999999999a|fc02221e231a15fa1',
    'cbrt|f408fffffcb923a2a|f402428a2ee8b0d3b',
    'cbrt|f4090000000000000|f402428a2f98d728c',
    'cbrt|fc090c80000000000|fc0247b4cd83f16b3',
    'cbrt|fc090cb999999999a|fc0247cc3ae0fe9ff',
    'cbrt|fc090cc0000000000|fc0247ced50bc2234',
    'cbrt|fc090cc6666666666|fc0247d16f2bf2444',
    'cbrt|f3fefffffffffffff|f3ff0000000000000',
    'cbrt|f3ff0000000000001|f3ff0000000000000',
    'cbrt|fbfefffffffffffff|fbff0000000000000',
    'cbrt|f3feb000000000000|f3fee3cf476542bd1',
    'cbrt|f3fd0000000000000|f3fe428a2f98d728b',
    'cbrt|f3ff4000000000000|f3ff13c484138704e',
    'cbrt|f4006db6db6db6db7|f3ff6b427f33fab31',
    'cbrt|f4018000000000000|f3ffd12ed0af1a27e',
    'cbrt|f403c000000000000|f40084aef28accd49',
    'cbrt|f403a800000000000|f4007d9d668054af8',
    'cbrt|f403b333333333333|f40080f22109df4e9',
    'cbrt|f4037000000000000|f4006c03d54c51819',
    'cbrt|f4038000000000000|f4007137449123ef6',
    'cbrt|f4065600000000000|f401633b6096dee04',
    'cbrt|f406573fae561f647|f40163a9ed0e84c82',
    'cbrt|f406573fae561f651|f40163a9ed0e84c83',
    'cbrt|f4065800000000000|f40163ec4d77a1b31',
    'cbrt|f4069000000000000|f401764636974629c',
    'cbrt|f4069100000000000|f4017695fdf24670e',
    'cbrt|fc069100000000000|fc017695fdf24670e',
    'cbrt|fc069300000000000|fc01773527052e27d',
    'cbrt|fc065500000000000|fc0162e2a7e932ad2',
    'cbrt|fc066880000000000|fc01698669df778a5',
    'cbrt|f0003986b3c0cf469|f2a9882ec87cfe049',
    'cbrt|f00045080ae75f218|f2a9a0c1a093f3332',
    'cbrt|f8003986b3c0cf469|faa9882ec87cfe049',
    'cbrt|f4340000000000000|f410965fea53d6e3d',
    'cbrt|fc3e0000000000000|fc140000000000000',
    'cbrt|f43e0000000000000|f4140000000000000',
    'cbrt|f3fe6a0902de00d1b|f3fec82380e565fb3',
    'cbrt|f433fffffffffffff|f410965fea53d6e3d',
    'cbrt|f4330000000000002|f410428a2f98d728c',
    'cbrt|fc1e65a0bc0000000|fc09688ff8f5bd17d',
    'cbrt|f5045d14d5aa2db9e|f4561be1678bff83e',
    'cbrt|f2011b11f2c609337|f35508b9081ded7e5',
    'cbrt|f73626ac586176bfe|f5115206acb95d392',
    'cbrt|f6ca0690875828ffd|f4ed454603fa1bf89',
    'cbrt|fe8f2f90c53a49086|fcd9ae20b363a842b',
    'cbrt|feea0c1a6d33bad31|fcf803f8f26704bcd',
    'cbrt|f301d5c8efee53ce4|f3aa8ae25555e86c5',
    'cbrt|f823212fc325d2e90|fab5a739f0f4673cd',
    'cbrt|f5640a50a22da9f50|f4760364a59633d7d',
    'cbrt|fd427a72bc543f9d0|fc6aceee1d250678d',
    'cbrt|ffe1658f1d9e06343|fd4a688a0d10a92c6',
    'cbrt|fd6a4c2a4d8d2c23c|fc781738056ac8266',
    'cbrt|f18f286882ccfd4e2|f32f0cd127348f328',
    'cbrt|f72d0553f1bb5b46c|f50e44c313fc3b2ec',
    'cbrt|ffaede095d81b1b55|fd398d2ec731b07af',
    'cbrt|f8f6564062235c396|fafc1a0451eb25e2f',
    'cbrt|f6772f51faf833448|f4d1ae03095ea7a7a',
    'cbrt|f4c00233730b9415a|f43f437625189d2d8',
    'cbrt|f20e97fec4c00e04c|f35978c06247a83b9',
    'cbrt|fcb625b982a89739f|fc3c0c00d6ed9e555',
    'cbrt|f0c31e33586c915ac|f2eb09b1ef387789a',
    'cbrt|f754663ede957e0a1|f51b68c5160e5257c',
    'cbrt|feb16bcb8fa6d7be5|fce51fd0724389420',
    'cbrt|fd191b2c71e2fc724|fc5d08c14a58be20e',
    'cbrt|f9d64bc9304f36e3b|fb46bb103fb1910d0',
    'cbrt|f403268eb50c65d90|f40051fb5725608bb',
    'cbrt|fc0437735518f4ce9|fc00b1d1f160488ba',
    'cbrt|fc0422fffefefc0db|fc00a81bf06d0002d',
    'cbrt|fc0349f2d5e852cd7|fc005f02670e16486',
    'cbrt|fc0255aed487d25c6|fc0019dc51aa2fd46',
    'cbrt|fc0400431fd47f2d7|fc0096836bc4ad23c',
    'cbrt|f402054c66092ff08|f40001c10c8987494',
    'cbrt|fc016ecc0a41aba98|fbffca213d0c14695',
    'cbrt|f403132df9f70a7c0|f4004a66cac00ab96',
    'cbrt|f402e1d36070a7d98|f4003c132a587c0f8',
    'cbrt|fc025c0bc552de41a|fc001b997b40974fd',
    'cbrt|f4022b632c7459948|f4000db6f1122234d',
    'cbrt|fbfe8f0725c668740|fbfed72c79952e4eb',
    'cbrt|f40414d852dd1f076|f400a11e31c60d873',
    'cbrt|fc01f91c8078ac8a0|fbfffdb182d61c871',
    'cbrt|fc03af166d5b2a02a|fc007fbabe94ba3d7',
    'cbrt|fc0370feda3b44c4e|fc006c57c9d6f14f9',
    'cbrt|f4024e61c58369210|f40017d6ac8368cc2',
    'cbrt|fbffb20d11f61d120|fbff314338fdefe1e',
    'cbrt|fc02b12eeab00210c|fc00310f1bd0da929',
    'cbrt|f4025195893a05530|f40018baa14de45e3',
    'cbrt|fc02a3f7bd3ca7742|fc002decb7f609f53',
    'cbrt|fc03dc0418be464bb|fc008c9f50e9a8ebb',
    'cbrt|f404181a33c071c40|f400a2bf5c13e0720',
    'cbrt|f4030cfcba5388686|f40047e784111216e',
    'cbrt|fbaf00715b5474f03|fbe442b9c3ee8f829',
    'cbrt|fbe71acc0529b467e|fbf708a339e2792f9',
    'cbrt|fbd219866e7ddb28f|fbf0083d83548e282',
    'cbrt|fbbf6f8ea7a41cd3c|fbe9ca72350d6a385',
    'cbrt|fbc05ae0abf4314d6|fbea1b4826d738fc0',
    'cbrt|fbcbe97f639ba3b9a|fbedf862f52e4ab48',
    'cbrt|f3a4ecd82ef3016d3|f3e0f988931babfc9',
    'cbrt|fbb01678f654d9777|fbe4a1ef088426f94',
    'cbrt|fbed770ec2a178ad9|fbf922c112e859c4f',
    'cbrt|f3dbc5e87d28e5640|f3f335d933089b0d4',
    'cbrt|fbb768c948cfb972d|fbe71f04c0236cc5f',
    'cbrt|f3b8f633a01662e31|f3e793c400eb58145',
    'cbrt|f3a86ca391a98415e|f3e220095de4f9d39',
    'cbrt|fbc8be8e577577e82|fbece92f057a9d6d7',
    'cbrt|f3e8da0fa203c2bb6|f3f78c1420ba4c82f',
    'cbrt|f3a151093ed85259f|f3dfbd63667eee968',
    'cbrt|fbf56cefd1fabaa00|fbfbc95aa2d13868a',
    'cbrt|fba8886e19017846a|fbe2272d00a49fa6e',
    'cbrt|fbe32c08846d53c3a|fbf5ac73f2eff811d',
    'cbrt|f3fb106e4a473547d|f3fd9ee39dd7859d1',
    'cbrt|fbc5e19584be37b8d|fbebf5a757f5bf184',
    'cbrt|f3b1dfd07b7660f17|f3e53ba26b4bf2009',
    'cbrt|fba810e71771270a0|fbe20583bc1bf4db8',
    'cbrt|fbd441abe266e3271|fbf0b683c1e87d976',
    'cbrt|fbdcff4c8389bfe3b|fbf396306855bd279',
    'sqrt|f0000000000000000|f0000000000000000',
    'sqrt|f8000000000000000|f8000000000000000',
    'sqrt|f7ff0000000000000|f7ff0000000000000',
    'sqrt|ffff0000000000000|!ValueError:math domain error',
    'sqrt|nan|nan',
    'sqrt|f3ff0000000000000|f3ff0000000000000',
    'sqrt|fbff0000000000000|!ValueError:math domain error',
    'sqrt|f3fe0000000000000|f3fe6a09e667f3bcd',
    'sqrt|fbfe0000000000000|!ValueError:math domain error',
    'sqrt|f4000000000000000|f3ff6a09e667f3bcd',
    'sqrt|fc000000000000000|!ValueError:math domain error',
    'sqrt|f3ff8000000000000|f3ff3988e1409212e',
    'sqrt|fbff8000000000000|!ValueError:math domain error',
    'sqrt|f4008000000000000|f3ffbb67ae8584caa',
    'sqrt|fc008000000000000|!ValueError:math domain error',
    'sqrt|f4024000000000000|f40094c583ada5b53',
    'sqrt|f4059000000000000|f4024000000000000',
    'sqrt|f408f400000000000|f403f9f6e4990f227',
    'sqrt|f0000000000000001|f1e60000000000000',
    'sqrt|f8000000000000001|!ValueError:math domain error',
    'sqrt|f0010000000000000|f2000000000000000',
    'sqrt|f8010000000000000|!ValueError:math domain error',
    'sqrt|f7fefffffffffffff|f5fefffffffffffff',
    'sqrt|fffefffffffffffff|!ValueError:math domain error',
    'sqrt|f3bc79ca10c924223|f3ddb7cdfd9d7bdbb',
    'sqrt|fbbc79ca10c924223|!ValueError:math domain error',
    'sqrt|f3e45798ee2308c3a|f3f1a36e2eb1c432d',
    'sqrt|f4480f0cf064dd592|f42374876e8000000',
    'sqrt|fc480f0cf064dd592|!ValueError:math domain error',
    'sqrt|f7e37e43c8800759c|f5f138d352e5096af',
    'sqrt|f400921fb54442d18|f3ffc5bf891b4ef6a',
    'sqrt|f3ff921fb54442d18|f3ff40d931ff62705',
    'sqrt|f3fe921fb54442d18|f3fec5bf891b4ef6a',
    'sqrt|f401921fb54442d18|f40040d931ff62705',
    'sqrt|f402921fb54442d18|f400c5bf891b4ef6a',
    'sqrt|fc00921fb54442d18|!ValueError:math domain error',
    'sqrt|f4005bf0a8b145769|f3ffa61298e1e069c',
    'sqrt|f40862e42fefa39ef|f403aa4499161cd47',
    'sqrt|f40862e42fefa39f0|f403aa4499161cd48',
    'sqrt|f408633ce8fb9f87d|f403aa79de5520e66',
    'sqrt|f408633ce8fb9f87e|f403aa79de5520e67',
    'sqrt|fc087490a3d70a3d7|!ValueError:math domain error',
    'sqrt|fc08749999999999a|!ValueError:math domain error',
    'sqrt|f408fffffcb923a2a|f403fffffe5c91d0a',
    'sqrt|f4090000000000000|f4040000000000000',
    'sqrt|fc090c80000000000|!ValueError:math domain error',
    'sqrt|fc090cb999999999a|!ValueError:math domain error',
    'sqrt|fc090cc0000000000|!ValueError:math domain error',
    'sqrt|fc090cc6666666666|!ValueError:math domain error',
    'sqrt|f3fefffffffffffff|f3fefffffffffffff',
    'sqrt|f3ff0000000000001|f3ff0000000000000',
    'sqrt|fbfefffffffffffff|!ValueError:math domain error',
    'sqrt|f3feb000000000000|f3fed64d51e0db1c6',
    'sqrt|f3fd0000000000000|f3fe0000000000000',
    'sqrt|f3ff4000000000000|f3ff1e3779b97f4a8',
    'sqrt|f4006db6db6db6db7|f3ffb0b80ef844ba1',
    'sqrt|f4018000000000000|f4003988e1409212e',
    'sqrt|f403c000000000000|f40152a7fa9d2f8ea',
    'sqrt|f403a800000000000|f4014975cd5768088',
    'sqrt|f403b333333333333|f4014dc87d61451da',
    'sqrt|f4037000000000000|f40132eee75770416',
    'sqrt|f4038000000000000|f4013988e1409212e',
    'sqrt|f4065600000000000|f402a2744ce9674f5',
    'sqrt|f406573fae561f647|f402a337b1f6ecbe9',
    'sqrt|f406573fae561f651|f402a337b1f6ecbef',
    'sqrt|f4065800000000000|f402a3ad12a1da160',
    'sqrt|f4069000000000000|f402c48c6001f0ac0',
    'sqrt|f4069100000000000|f402c51d19a043914',
    'sqrt|fc069100000000000|!ValueError:math domain error',
    'sqrt|fc069300000000000|!ValueError:math domain error',
    'sqrt|fc065500000000000|!ValueError:math domain error',
    'sqrt|fc066880000000000|!ValueError:math domain error',
    'sqrt|f0003986b3c0cf469|f1fee56a1c855d1b9',
    'sqrt|f00045080ae75f218|f1ff09df5a33c92fd',
    'sqrt|f8003986b3c0cf469|!ValueError:math domain error',
    'sqrt|f4340000000000000|f4196a09e667f3bcd',
    'sqrt|fc3e0000000000000|!ValueError:math domain error',
    'sqrt|f43e0000000000000|f41e6a09e667f3bcd',
    'sqrt|f3fe6a0902de00d1b|f3feae897249f7802',
    'sqrt|f433fffffffffffff|f4196a09e667f3bcc',
    'sqrt|f4330000000000002|f4190000000000001',
    'sqrt|fc1e65a0bc0000000|!ValueError:math domain error',
    'sqrt|f3e218275f7334ade|f3f07abbab1d73cb4',
    'sqrt|f4f810b5b5c612446|f47b75aae2fe96027',
    'sqrt|f4913e6d9f696b15b|f4481d834e2d0df7e',
    'sqrt|f46c01dbbecbabd6c|f4356b59b1c6f6ca2',
    'sqrt|f41b183731732406d|f40d0bd592594d8be',
    'sqrt|f6c07cd609e6566d5|f55fb993154604d6f',
    'sqrt|f6ddc699587f7e966|f56e5524284fa0994',
    'sqrt|f17d4d748c581ef98|f2be242c101d2f4fa',
    'sqrt|f65d217df0595b032|f52e103b3d7a5594c',
    'sqrt|f4b86da1593ff7c6c|f45bb0ab55488f77e',
    'sqrt|f46169f917915073e|f4303068cf6f350f1',
    'sqrt|f78a07c681479c2da|f5c46f7edf1acceb0',
    'sqrt|f7bda716b4b64fa54|f5de491b1d8195c0a',
    'sqrt|f7e0374b52ba06281|f5ef8f3a4181b3420',
    'sqrt|f7961ab9cd82dce19|f5ca7c77b592aaa70',
    'sqrt|f57c5c51b95f8df5e|f4bda64d7443ee7bf',
    'sqrt|f413030c5565b9580|f409018503219a973',
    'sqrt|f3120ff16daf5e551|f388752451bf5ce87',
    'sqrt|f4b36fc03be5c700a|f45932d44e9161ec9',
    'sqrt|f4ffdfca81443434d|f47f5e7753fbfbc0e',
    'sqrt|f1a1297c203e16e99|f2d013f6c84e6f72d',
    'sqrt|f5373f8abe368c9a0|f49b1e03048e126f6',
    'sqrt|f56c33d9291784802|f4b58d03015668c6a',
    'sqrt|f3eb94607152f2d1f|f3f541bef52fe20f0',
    'sqrt|f557490d0f901e586|f4ab223c789e9cc30',
    'sqrt|f40403776cf54a170|f4016c7b4b70e0df2',
    'sqrt|f4043e4c32776c53d|f40193b18558ac552',
    'sqrt|f40435418af795e6b|f4018deb1ef2e3ab6',
    'sqrt|f402cffa02c467999|f400e765ae4c2c448',
    'sqrt|f4030c6a630ac74cb|f401062260f0cc855',
    'sqrt|f403e8ab5f8970efd|f40161b1a345b6e64',
    'sqrt|f4029d4c1c8387d84|f400cc0249bdb9bc1',
    'sqrt|f40336d753a1f9d1d|f4011a174b2067778',
    'sqrt|f4013169246315203|f400179db63d7f861',
    'sqrt|f4042c88be37725b7|f4018844615c6aa44',
    'sqrt|f403230f9b5471f99|f40110f7d82deabcc',
    'sqrt|f402bdbfd15350d35|f400ddba425117c8c',
    'sqrt|f402e769dbce2a5c1|f400f38e36896f7d4',
    'sqrt|f4037d3955abbe445|f401386639c8e14a9',
    'sqrt|f4011baf69cf43698|f4000d7cc0b89fa18',
    'sqrt|f40340234ea35bdd5|f4011e47437db2484',
    'sqrt|f40412fa0b83ba060|f4017737a6e36fcb8',
    'sqrt|f4032e47e6ddc8f1b|f401162dfbacd1635',
    'sqrt|f403c7c8d6df3ab3b|f4015595f5204539f',
    'sqrt|f4033de384981d2ab|f4011d455d53d6a86',
    'sqrt|f4034aaf523d485e6|f40122f4b43acd69f',
    'sqrt|f401a6647bcba6a09|f40048d5c52f94e74',
    'sqrt|f403155abd87ae370|f4010a76a0fd884cc',
    'sqrt|f4043129afaac554c|f4018b46bd2d37c80',
    'sqrt|f402e1e51c77ce6fe|f400f0b82e8fa6af9',
    'degrees|f0000000000000000|f0000000000000000',
    'degrees|f8000000000000000|f8000000000000000',
    'degrees|f7ff0000000000000|f7ff0000000000000',
    'degrees|ffff0000000000000|ffff0000000000000',
    'degrees|nan|nan',
    'degrees|f3ff0000000000000|f404ca5dc1a63c1f8',
    'degrees|fbff0000000000000|fc04ca5dc1a63c1f8',
    'degrees|f3fe0000000000000|f403ca5dc1a63c1f8',
    'degrees|fbfe0000000000000|fc03ca5dc1a63c1f8',
    'degrees|f4000000000000000|f405ca5dc1a63c1f8',
    'degrees|fc000000000000000|fc05ca5dc1a63c1f8',
    'degrees|f3ff8000000000000|f40557c6513cad17a',
    'degrees|fbff8000000000000|fc0557c6513cad17a',
    'degrees|f4008000000000000|f40657c6513cad17a',
    'degrees|fc008000000000000|fc0657c6513cad17a',
    'degrees|f4024000000000000|f4081e7a9907e593b',
    'degrees|f4059000000000000|f40b66193f49def8a',
    'degrees|f408f400000000000|f40ebf9f8f1c56b6c',
    'degrees|f0000000000000001|f0000000000000039',
    'degrees|f8000000000000001|f8000000000000039',
    'degrees|f0010000000000000|f006ca5dc1a63c1f8',
    'degrees|f8010000000000000|f806ca5dc1a63c1f8',
    'degrees|f7fefffffffffffff|f7ff0000000000000',
    'degrees|fffefffffffffffff|ffff0000000000000',
    'degrees|f3bc79ca10c924223|f3c25236ef1b4e0fd',
    'degrees|fbbc79ca10c924223|fbc25236ef1b4e0fd',
    'degrees|f3e45798ee2308c3a|f3ea339ab8414ce69',
    'degrees|f4480f0cf064dd592|f44de5506ad08bee3',
    'degrees|fc480f0cf064dd592|fc4de5506ad08bee3',
    'degrees|f7e37e43c8800759c|f7e95638a23f1bc66',
    'degrees|f400921fb54442d18|f4066800000000000',
    'degrees|f3ff921fb54442d18|f4056800000000000',
    'degrees|f3fe921fb54442d18|f4046800000000000',
    'degrees|f401921fb54442d18|f4076800000000000',
    'degrees|f402921fb54442d18|f4086800000000000',
    'degrees|fc00921fb54442d18|fc066800000000000',
    'degrees|f4005bf0a8b145769|f406377dfdb666cf5',
    'degrees|f40862e42fefa39ef|f40e3db71b8e501e6',
    'degrees|f40862e42fefa39f0|f40e3db71b8e501e6',
    'degrees|f408633ce8fb9f87d|f40e3e06895533b26',
    'degrees|f408633ce8fb9f87e|f40e3e06895533b26',
    'degrees|fc087490a3d70a3d7|fc0e4d899bbe9b1fe',
    'degrees|fc08749999999999a|fc0e4d91a139acc0f',
    'degrees|f408fffffcb923a2a|f40eca5dbeb73f63b',
    'degrees|f4090000000000000|f40eca5dc1a63c1f8',
    'degrees|fc090c80000000000|fc0ee0bf559ada0f1',
    'degrees|fc090cb999999999a|fc0ee126778005dca',
    'degrees|fc090cc0000000000|fc0ee131ed0b439e1',
    'degrees|fc090cc6666666666|fc0ee13d6296815f8',
    'degrees|f3fefffffffffffff|f404ca5dc1a63c1f7',
    'degrees|f3ff0000000000001|f404ca5dc1a63c1fa',
    'degrees|fbfefffffffffffff|fc04ca5dc1a63c1f7',
    'degrees|f3feb000000000000|f40482bf1b6442ba9',
    'degrees|f3fd0000000000000|f402ca5dc1a63c1f8',
    'degrees|f3ff4000000000000|f4051e7a9907e593b',
    'degrees|f4006db6db6db6db7|f40647678a522af1f',
    'degrees|f4018000000000000|f40757c6513cad17a',
    'degrees|f403c000000000000|f40991120971749b9',
    'degrees|f403a800000000000|f4097b95a45da9ca1',
    'degrees|f403b333333333333|f409859c7e33b31ac',
    'degrees|f4037000000000000|f4094973632f7b36a',
    'degrees|f4038000000000000|f40957c6513cad17a',
    'degrees|f4065600000000000|f40c322ca05a0a291',
    'degrees|f406573fae561f647|f40c334ad1d727e52',
    'degrees|f406573fae561f651|f40c334ad1d727e5b',
    'degrees|f4065800000000000|f40c33f6fe1bb0653',
    'degrees|f4069000000000000|f40c66193f49def8a',
    'degrees|f4069100000000000|f40c66fe6e2ab216b',
    'degrees|fc069100000000000|fc0c66fe6e2ab216b',
    'degrees|fc069300000000000|fc0c68c8cbec5852d',
    'degrees|fc065500000000000|fc0c31477179370b0',
    'degrees|fc066880000000000|fc0c42bc83994bd53',
    'degrees|f0003986b3c0cf469|f0049c003c28a0fc7',
    'degrees|f00045080ae75f218|f004ee66ae9727958',
    'degrees|f8003986b3c0cf469|f8049c003c28a0fc7',
    'degrees|f4340000000000000|f439ca5dc1a63c1f8',
    'degrees|fc3e0000000000000|fc43ca5dc1a63c1f8',
    'degrees|f43e0000000000000|f443ca5dc1a63c1f8',
    'degrees|f3fe6a0902de00d1b|f404441c5b218d12b',
    'degrees|f433fffffffffffff|f439ca5dc1a63c1f7',
    'degrees|f4330000000000002|f438ca5dc1a63c1fc',
    'degrees|fc1e65a0bc0000000|fc24402a452159f9d',
    'degrees|fb2903693c2c38acb|fb2ed079471cc2fc8',
    'degrees|fb5c7eec13397893b|fb6256cf4be8378d2',
    'degrees|f96c639cbcf08e3d0|f9723e5c537b8bba9',
    'degrees|f69125509a061cca0|f6970696cfdb8f7fb',
    'degrees|f405719d27825ca05|f40b4ae5432f08c8d',
    'degrees|f9a1e3cc3302c5635|f9a7b11e41344bd18',
    'degrees|fdc7631d94995ecf2|fdcd3dea7d1ca2795',
    'degrees|fe05906ae02eea51e|fe0b6678ed65fb4e5',
    'degrees|f5be24eca89163634|f5c4063d5690fcfb9',
    'degrees|f7123ccd35b07fd96|f7181b9d941f5965a',
    'degrees|ff4a09a84916a2751|ff4fdba85dd96c7c1',
    'degrees|f2a911ee5ec515680|f2aeea78c85b9c3e7',
    'degrees|fbf4285be9996c520|fbfa09507cbf0a6ba',
    'degrees|f4aad66969c295340|f4b0a5226fac3d181',
    'degrees|fbec54d1f7bf65234|fbf2311e3ba983b8f',
    'degrees|fdb1767e855d14733|fdb74f43c0ebc4f7f',
    'degrees|ff2a0ab58396fe180|ff2fdd8a6b1cf8fcc',
    'degrees|ff241b6df5f5d7868|ff29fb7a876220326',
    'degrees|f0b84d9e435b6d8b4|f0be2aaba9ae7ef9d',
    'degrees|f560226e7bd13f3c1|f566040203ac9cac1',
    'degrees|f8c65f9c2a254fd36|f8cc3ac7148d8efdc',
    'degrees|fc480635663f366b3|fc4dd57b90abc29d4',
    'degrees|f3ac3f7f018646fd2|f3b21e071dc600298',
    'degrees|f8000000020fcbfb0|f80000007620876cf',
    'degrees|f2f5e54d4c8af1d5c|f2fbb277038fe5f84',
    'degrees|f411242fad1b634b4|f4170594270547d16',
    'degrees|f4121188f370e6ea0|f417e9c331324bb64',
    'degrees|fc12772d54bb2cb24|fc184fe0406db92c8',
    'degrees|f411ce67cc3c8659c|f4179df78670ff9d5',
    'degrees|f41245d4148485db8|f41823b2609c81913',
    'degrees|fc121e31e4369b5a4|fc180037097387320',
    'degrees|f410effa72bd39500|f416bc05db380c54e',
    'degrees|fc12da8dfdee598fe|fc18a8d7ea6d6fe48',
    'degrees|fc116acfa4d6d05dc|fc1744ce2e64aaf8d',
    'degrees|fc12211aef7760614|fc1802d208f2cd591',
    'degrees|f41204e78c75fff70|f417d325cec51f1e5',
    'degrees|f40e8a883bda56660|f41461341c81a1816',
    'degrees|f4117b3be1a9888c8|f417538202ac57f3e',
    'degrees|f4103ba2930920270|f4161a9239f0221e5',
    'degrees|fc113c7f9d35c8aba|fc171b581c840813a',
    'degrees|f411cd6517e39a610|f4179d0febbdd9669',
    'degrees|fc11f0e43a710469a|fc17bcd725ab12d9a',
    'degrees|fc10cae78d4090804|fc169ad529fb31320',
    'degrees|fc127c10ee823ae19|fc185440be2d995a4',
    'degrees|f412d231f1d433eda|f418a15c0bb870177',
    'degrees|f412d216efd7d368c|f418a143ddff9a649',
    'degrees|fc100bde1dd94f270|fc15df9d7bb804fec',
    'degrees|fc126850453d546f9|fc184291c8cbae9b4',
    'degrees|f411374af142ddc4c|f41716af0aaa74d22',
    'degrees|fc129183c70ac872f|fc1867746758d62b7',
    'radians|f0000000000000000|f0000000000000000',
    'radians|f8000000000000000|f8000000000000000',
    'radians|f7ff0000000000000|f7ff0000000000000',
    'radians|ffff0000000000000|ffff0000000000000',
    'radians|nan|nan',
    'radians|f3ff0000000000000|f3f91df46a2529d39',
    'radians|fbff0000000000000|fbf91df46a2529d39',
    'radians|f3fe0000000000000|f3f81df46a2529d39',
    'radians|fbfe0000000000000|fbf81df46a2529d39',
    'radians|f4000000000000000|f3fa1df46a2529d39',
    'radians|fc000000000000000|fbfa1df46a2529d39',
    'radians|f3ff8000000000000|f3f9acee9f37bebd6',
    'radians|fbff8000000000000|fbf9acee9f37bebd6',
    'radians|f4008000000000000|f3faacee9f37bebd6',
    'radians|fc008000000000000|fbfaacee9f37bebd6',
    'radians|f4024000000000000|f3fc657184ae74487',
    'radians|f4059000000000000|f3ffbecde5da115a9',
    'radians|f408f400000000000|f4031740afa84ad8a',
    'radians|f0000000000000001|f0000000000000000',
    'radians|f8000000000000001|f8000000000000000',
    'radians|f0010000000000000|f0000477d1a894a75',
    'radians|f8010000000000000|f8000477d1a894a75',
    'radians|f7fefffffffffffff|f7f91df46a2529d38',
    'radians|fffefffffffffffff|fff91df46a2529d38',
    'radians|f3bc79ca10c924223|f3b6a5fea5ec6fd1d',
    'radians|fbbc79ca10c924223|fbb6a5fea5ec6fd1d',
    'radians|f3e45798ee2308c3a|f3de7fcd4d572dfe8',
    'radians|f4480f0cf064dd592|f4422ec430581f40c',
    'radians|fc480f0cf064dd592|fc422ec430581f40c',
    'radians|f7e37e43c8800759c|f7ddaafe6d51317bb',
    'radians|f400921fb54442d18|f3fac12d39c144c9d',
    'radians|f3ff921fb54442d18|f3f9c12d39c144c9d',
    'radians|f3fe921fb54442d18|f3f8c12d39c144c9d',
    'radians|f401921fb54442d18|f3fbc12d39c144c9d',
    'radians|f402921fb54442d18|f3fcc12d39c144c9d',
    'radians|fc00921fb54442d18|fbfac12d39c144c9d',
    'radians|f4005bf0a8b145769|f3fa84a71d724bc61',
    'radians|f40862e42fefa39ef|f4028c6ade017a5fe',
    'radians|f40862e42fefa39f0|f4028c6ade017a5ff',
    'radians|f408633ce8fb9f87d|f4028ccdf8b8fabe7',
    'radians|f408633ce8fb9f87e|f4028ccdf8b8fabe8',
    'radians|fc087490a3d70a3d7|fc02a028babc88f9f',
    'radians|fc08749999999999a|fc02a032bce41713c',
    'radians|f408fffffcb923a2a|f4031df46850a7b6b',
    'radians|f4090000000000000|f4031df46a2529d39',
    'radians|fc090c80000000000|fc032bead953fa5e6',
    'radians|fc090cb999999999a|fc032c2b305242bb1',
    'radians|fc090cc0000000000|fc032c32566e83a8e',
    'radians|fc090cc6666666666|fc032c397c8ac496b',
    'radians|f3fefffffffffffff|f3f91df46a2529d38',
    'radians|f3ff0000000000001|f3f91df46a2529d3a',
    'radians|fbfefffffffffffff|fbf91df46a2529d38',
    'radians|f3feb000000000000|f3f8e28c731eb6950',
    'radians|f3fd0000000000000|f3f71df46a2529d39',
    'radians|f3ff4000000000000|f3f9657184ae74487',
    'radians|f4006db6db6db6db7|f3fa9881bc35172e4',
    'radians|f4018000000000000|f3fbacee9f37bebd6',
    'radians|f403c000000000000|f3fdf46bb9c109324',
    'radians|f403a800000000000|f3fdd99ccfcd8d466',
    'radians|f403b333333333333|f3fde61f813f2d814',
    'radians|f4037000000000000|f3fd9b0f58956c202',
    'radians|f4038000000000000|f3fdacee9f37bebd6',
    'radians|f4065600000000000|f4007e0485cda5e0a',
    'radians|f406573fae561f647|f4007f699c1a3d817',
    'radians|f406573fae561f651|f4007f699c1a3d823',
    'radians|f4065800000000000|f40080406ea1f0345',
    'radians|f4069000000000000|f400becde5da115a9',
    'radians|f4069100000000000|f400bfebda4436846',
    'radians|fc069100000000000|fc00bfebda4436846',
    'radians|fc069300000000000|fc00c227c31880d81',
    'radians|fc065500000000000|fc007ce6916380b6d',
    'radians|fc066880000000000|fc0092aeaf7955667',
    'radians|f0003986b3c0cf469|f000010107896c6b5',
    'radians|f00045080ae75f218|f00001346f71b54d9',
    'radians|f8003986b3c0cf469|f800010107896c6b5',
    'radians|f4340000000000000|f42e1df46a2529d39',
    'radians|fc3e0000000000000|fc381df46a2529d39',
    'radians|f43e0000000000000|f4381df46a2529d39',
    'radians|f3fe6a0902de00d1b|f3f89465aee42c263',
    'radians|f433fffffffffffff|f42e1df46a2529d38',
    'radians|f4330000000000002|f42d1df46a2529d3b',
    'radians|fc1e65a0bc0000000|fc188f7962c7a8817',
    'radians|fb0b2f59a52c3c82d|fb0552d86c1ad5709',
    'radians|ffae043af98f977b0|ffa822ae1bf0eae05',
    'radians|fb860943c853a5679|fb80284db89ca1f3a',
    'radians|fa62719c713d11f5c|fa5c9cdc0c6d5a16e',
    'radians|fdf1165dbeb48ccee|fdeb36f02213fed6e',
    'radians|f1510b0a2e14aba08|f14b2a4949b9e9f3d',
    'radians|f269799f091505386|f263a5ce9543ba4a5',
    'radians|f963c693241f3324b|f95dfbc3cff0142af',
    'radians|fc1f3750c7822be82|fc195bbe282eb7193',
    'radians|f81f2757c7d365aef|f81949e6b396065f4',
    'radians|f2da0a30c7796f6f2|f2d4295672ef27efd',
    'radians|fc514885c8560e63a|fc4b6ef697c1d6012',
    'radians|f5498b8071bc46c2e|f543b9c799079b813',
    'radians|f20a336546b9ddc08|f204575d3bb8e42c2',
    'radians|f6516ea7f808e943d|f64b998f0f411b114',
    'radians|f7632d88763399f36|f75d50d0ceae62813',
    'radians|f70e12934e0294328|f70832b4241813e55',
    'radians|fba4be0c44e917a92|fb9ef23d855b02b0e',
    'radians|f6550e31ecde31991|f64f2dcf8c51066f3',
    'radians|f9812dbf6fe71728e|f97b510e3727ff587',
    'radians|f537139a356941e2e|f53133d9ceb6f31b2',
    'radians|f5bcf8d5f4b6b2a13|f5b719f4175741dda',
    'radians|f6296698402590832|f623908ddd360ed74',
    'radians|f7d960b5d14782f91|f7d389fb298691879',
    'radians|f45815c1725519c31|f45236418bd422790',
    'radians|fc12b749ad455c3aa|fc0ceab06e43a4f3c',
    'radians|fc113aa7c2726aeae|fc0b5f792dd5da40c',
    'radians|fc0e935df3c4753d0|fc08c290b52d832fa',
    'radians|f4123597e31a3daca|f40c59d1acf6813dd',
    'radians|f40f61f3a493922f0|f4098b5e2d336a961',
    'radians|fc0ebed8418301070|fc08f3216053b2656',
    'radians|f4124203ad0029a04|f40c67b1889e5745e',
    'radians|fc10f14e9f2b5dc04|fc0b15bfaa2ade1cf',
    'radians|fc127808470304db2|fc0ca4083adc0f523',
    'radians|f40d476cd4852f1c0|f4076dbcc4156c9bf',
    'radians|fc12c8d01cdeb86b3|fc0cfe43d3e7f4426',
    'radians|f4123bb3c6a640f88|f40c60a48e66b19bd',
    'radians|f412dc3f2643dbb38|f40d09fc7fa0a6864',
    'radians|fc118b65ab8a21d4c|fc0bb9a9b0d1c6a52',
    'radians|fc12676d821c9d7cc|fc0c917c134164073',
    'radians|f40f131bbb5943dc0|f409334c88125d287',
    'radians|f4128905072e69176|f40cb701d4bea6251',
    'radians|f41266025c5a364b0|f40c8fe66f8167803',
    'radians|f4113a1789f3b4680|f40b5ed8153f23f6f',
    'radians|fc121a1f9b18a35c8|fc0c3b228ac44c3b8',
    'radians|fc126fd1ff91855fa|fc0c9adbf62ef1736',
    'radians|fc107cab869719998|fc0aa9366628c83b6',
    'radians|f412afcf8c6082c34|f40ce2565423dd3c6',
    'radians|fc0dedcfe6345db60|fc0813cbf517bda4a',
    'radians|fc11a9cb706aa54d8|fc0bdb9e0299ec31b',
    'fabs|f0000000000000000|f0000000000000000',
    'fabs|f8000000000000000|f0000000000000000',
    'fabs|f7ff0000000000000|f7ff0000000000000',
    'fabs|ffff0000000000000|f7ff0000000000000',
    'fabs|nan|nan',
    'fabs|f3ff0000000000000|f3ff0000000000000',
    'fabs|fbff0000000000000|f3ff0000000000000',
    'fabs|f3fe0000000000000|f3fe0000000000000',
    'fabs|fbfe0000000000000|f3fe0000000000000',
    'fabs|f4000000000000000|f4000000000000000',
    'fabs|fc000000000000000|f4000000000000000',
    'fabs|f3ff8000000000000|f3ff8000000000000',
    'fabs|fbff8000000000000|f3ff8000000000000',
    'fabs|f4008000000000000|f4008000000000000',
    'fabs|fc008000000000000|f4008000000000000',
    'fabs|f4024000000000000|f4024000000000000',
    'fabs|f4059000000000000|f4059000000000000',
    'fabs|f408f400000000000|f408f400000000000',
    'fabs|f0000000000000001|f0000000000000001',
    'fabs|f8000000000000001|f0000000000000001',
    'fabs|f0010000000000000|f0010000000000000',
    'fabs|f8010000000000000|f0010000000000000',
    'fabs|f7fefffffffffffff|f7fefffffffffffff',
    'fabs|fffefffffffffffff|f7fefffffffffffff',
    'fabs|f3bc79ca10c924223|f3bc79ca10c924223',
    'fabs|fbbc79ca10c924223|f3bc79ca10c924223',
    'fabs|f3e45798ee2308c3a|f3e45798ee2308c3a',
    'fabs|f4480f0cf064dd592|f4480f0cf064dd592',
    'fabs|fc480f0cf064dd592|f4480f0cf064dd592',
    'fabs|f7e37e43c8800759c|f7e37e43c8800759c',
    'fabs|f400921fb54442d18|f400921fb54442d18',
    'fabs|f3ff921fb54442d18|f3ff921fb54442d18',
    'fabs|f3fe921fb54442d18|f3fe921fb54442d18',
    'fabs|f401921fb54442d18|f401921fb54442d18',
    'fabs|f402921fb54442d18|f402921fb54442d18',
    'fabs|fc00921fb54442d18|f400921fb54442d18',
    'fabs|f4005bf0a8b145769|f4005bf0a8b145769',
    'fabs|f40862e42fefa39ef|f40862e42fefa39ef',
    'fabs|f40862e42fefa39f0|f40862e42fefa39f0',
    'fabs|f408633ce8fb9f87d|f408633ce8fb9f87d',
    'fabs|f408633ce8fb9f87e|f408633ce8fb9f87e',
    'fabs|fc087490a3d70a3d7|f4087490a3d70a3d7',
    'fabs|fc08749999999999a|f408749999999999a',
    'fabs|f408fffffcb923a2a|f408fffffcb923a2a',
    'fabs|f4090000000000000|f4090000000000000',
    'fabs|fc090c80000000000|f4090c80000000000',
    'fabs|fc090cb999999999a|f4090cb999999999a',
    'fabs|fc090cc0000000000|f4090cc0000000000',
    'fabs|fc090cc6666666666|f4090cc6666666666',
    'fabs|f3fefffffffffffff|f3fefffffffffffff',
    'fabs|f3ff0000000000001|f3ff0000000000001',
    'fabs|fbfefffffffffffff|f3fefffffffffffff',
    'fabs|f3feb000000000000|f3feb000000000000',
    'fabs|f3fd0000000000000|f3fd0000000000000',
    'fabs|f3ff4000000000000|f3ff4000000000000',
    'fabs|f4006db6db6db6db7|f4006db6db6db6db7',
    'fabs|f4018000000000000|f4018000000000000',
    'fabs|f403c000000000000|f403c000000000000',
    'fabs|f403a800000000000|f403a800000000000',
    'fabs|f403b333333333333|f403b333333333333',
    'fabs|f4037000000000000|f4037000000000000',
    'fabs|f4038000000000000|f4038000000000000',
    'fabs|f4065600000000000|f4065600000000000',
    'fabs|f406573fae561f647|f406573fae561f647',
    'fabs|f406573fae561f651|f406573fae561f651',
    'fabs|f4065800000000000|f4065800000000000',
    'fabs|f4069000000000000|f4069000000000000',
    'fabs|f4069100000000000|f4069100000000000',
    'fabs|fc069100000000000|f4069100000000000',
    'fabs|fc069300000000000|f4069300000000000',
    'fabs|fc065500000000000|f4065500000000000',
    'fabs|fc066880000000000|f4066880000000000',
    'fabs|f0003986b3c0cf469|f0003986b3c0cf469',
    'fabs|f00045080ae75f218|f00045080ae75f218',
    'fabs|f8003986b3c0cf469|f0003986b3c0cf469',
    'fabs|f4340000000000000|f4340000000000000',
    'fabs|fc3e0000000000000|f43e0000000000000',
    'fabs|f43e0000000000000|f43e0000000000000',
    'fabs|f3fe6a0902de00d1b|f3fe6a0902de00d1b',
    'fabs|f433fffffffffffff|f433fffffffffffff',
    'fabs|f4330000000000002|f4330000000000002',
    'fabs|fc1e65a0bc0000000|f41e65a0bc0000000',
    'fabs|f342ada364fe8694e|f342ada364fe8694e',
    'fabs|faa308035bfd0bc14|f2a308035bfd0bc14',
    'fabs|f4575d51661663708|f4575d51661663708',
    'fabs|f45b56c3eccbb631d|f45b56c3eccbb631d',
    'fabs|feae7310bcc13a722|f6ae7310bcc13a722',
    'fabs|f10cad7b333f660ed|f10cad7b333f660ed',
    'fabs|faf80e62c763ce43e|f2f80e62c763ce43e',
    'fabs|f564e318ddd00cbce|f564e318ddd00cbce',
    'fabs|f31e1d35ddcc2be44|f31e1d35ddcc2be44',
    'fabs|fcf313b2abd381003|f4f313b2abd381003',
    'fabs|fd2138ff2645b807a|f52138ff2645b807a',
    'fabs|f758189a8a53ed438|f758189a8a53ed438',
    'fabs|ff4a231c690d3a534|f74a231c690d3a534',
    'fabs|f8192301254e62a97|f0192301254e62a97',
    'fabs|f8bf5657319c6ff19|f0bf5657319c6ff19',
    'fabs|ffafce6298efa0c98|f7afce6298efa0c98',
    'fabs|f3314e2df7e353f92|f3314e2df7e353f92',
    'fabs|f6f15bde1750ea5a2|f6f15bde1750ea5a2',
    'fabs|fef669a40e0fe96c5|f6f669a40e0fe96c5',
    'fabs|f9055fd90cd242b00|f1055fd90cd242b00',
    'fabs|fe2dc6a0000ed1b5f|f62dc6a0000ed1b5f',
    'fabs|f07247ecee7ffaeea|f07247ecee7ffaeea',
    'fabs|f28a7bbab1c5a5fae|f28a7bbab1c5a5fae',
    'fabs|fdc244d6eb6131ede|f5c244d6eb6131ede',
    'fabs|f8000001523911633|f0000001523911633',
    'ulp|f0000000000000000|f0000000000000001',
    'ulp|f8000000000000000|f0000000000000001',
    'ulp|f7ff0000000000000|f7ff0000000000000',
    'ulp|ffff0000000000000|f7ff0000000000000',
    'ulp|nan|nan',
    'ulp|f3ff0000000000000|f3cb0000000000000',
    'ulp|fbff0000000000000|f3cb0000000000000',
    'ulp|f3fe0000000000000|f3ca0000000000000',
    'ulp|fbfe0000000000000|f3ca0000000000000',
    'ulp|f4000000000000000|f3cc0000000000000',
    'ulp|fc000000000000000|f3cc0000000000000',
    'ulp|f3ff8000000000000|f3cb0000000000000',
    'ulp|fbff8000000000000|f3cb0000000000000',
    'ulp|f4008000000000000|f3cc0000000000000',
    'ulp|fc008000000000000|f3cc0000000000000',
    'ulp|f4024000000000000|f3ce0000000000000',
    'ulp|f4059000000000000|f3d10000000000000',
    'ulp|f408f400000000000|f3d40000000000000',
    'ulp|f0000000000000001|f0000000000000001',
    'ulp|f8000000000000001|f0000000000000001',
    'ulp|f0010000000000000|f0000000000000001',
    'ulp|f8010000000000000|f0000000000000001',
    'ulp|f7fefffffffffffff|f7ca0000000000000',
    'ulp|fffefffffffffffff|f7ca0000000000000',
    'ulp|f3bc79ca10c924223|f3880000000000000',
    'ulp|fbbc79ca10c924223|f3880000000000000',
    'ulp|f3e45798ee2308c3a|f3b00000000000000',
    'ulp|f4480f0cf064dd592|f4140000000000000',
    'ulp|fc480f0cf064dd592|f4140000000000000',
    'ulp|f7e37e43c8800759c|f7af0000000000000',
    'ulp|f400921fb54442d18|f3cc0000000000000',
    'ulp|f3ff921fb54442d18|f3cb0000000000000',
    'ulp|f3fe921fb54442d18|f3ca0000000000000',
    'ulp|f401921fb54442d18|f3cd0000000000000',
    'ulp|f402921fb54442d18|f3ce0000000000000',
    'ulp|fc00921fb54442d18|f3cc0000000000000',
    'ulp|f4005bf0a8b145769|f3cc0000000000000',
    'ulp|f40862e42fefa39ef|f3d40000000000000',
    'ulp|f40862e42fefa39f0|f3d40000000000000',
    'ulp|f408633ce8fb9f87d|f3d40000000000000',
    'ulp|f408633ce8fb9f87e|f3d40000000000000',
    'ulp|fc087490a3d70a3d7|f3d40000000000000',
    'ulp|fc08749999999999a|f3d40000000000000',
    'ulp|f408fffffcb923a2a|f3d40000000000000',
    'ulp|f4090000000000000|f3d50000000000000',
    'ulp|fc090c80000000000|f3d50000000000000',
    'ulp|fc090cb999999999a|f3d50000000000000',
    'ulp|fc090cc0000000000|f3d50000000000000',
    'ulp|fc090cc6666666666|f3d50000000000000',
    'ulp|f3fefffffffffffff|f3ca0000000000000',
    'ulp|f3ff0000000000001|f3cb0000000000000',
    'ulp|fbfefffffffffffff|f3ca0000000000000',
    'ulp|f3feb000000000000|f3ca0000000000000',
    'ulp|f3fd0000000000000|f3c90000000000000',
    'ulp|f3ff4000000000000|f3cb0000000000000',
    'ulp|f4006db6db6db6db7|f3cc0000000000000',
    'ulp|f4018000000000000|f3cd0000000000000',
    'ulp|f403c000000000000|f3cf0000000000000',
    'ulp|f403a800000000000|f3cf0000000000000',
    'ulp|f403b333333333333|f3cf0000000000000',
    'ulp|f4037000000000000|f3cf0000000000000',
    'ulp|f4038000000000000|f3cf0000000000000',
    'ulp|f4065600000000000|f3d20000000000000',
    'ulp|f406573fae561f647|f3d20000000000000',
    'ulp|f406573fae561f651|f3d20000000000000',
    'ulp|f4065800000000000|f3d20000000000000',
    'ulp|f4069000000000000|f3d20000000000000',
    'ulp|f4069100000000000|f3d20000000000000',
    'ulp|fc069100000000000|f3d20000000000000',
    'ulp|fc069300000000000|f3d20000000000000',
    'ulp|fc065500000000000|f3d20000000000000',
    'ulp|fc066880000000000|f3d20000000000000',
    'ulp|f0003986b3c0cf469|f0000000000000001',
    'ulp|f00045080ae75f218|f0000000000000001',
    'ulp|f8003986b3c0cf469|f0000000000000001',
    'ulp|f4340000000000000|f4000000000000000',
    'ulp|fc3e0000000000000|f40a0000000000000',
    'ulp|f43e0000000000000|f40a0000000000000',
    'ulp|f3fe6a0902de00d1b|f3ca0000000000000',
    'ulp|f433fffffffffffff|f3ff0000000000000',
    'ulp|f4330000000000002|f3ff0000000000000',
    'ulp|fc1e65a0bc0000000|f3ea0000000000000',
    'ulp|f3a8276e212869d2d|f3740000000000000',
    'ulp|f2fd2b37413dc3022|f2c90000000000000',
    'ulp|fe7c12de973d70bdf|f6480000000000000',
    'ulp|f7b410e989d474c34|f7800000000000000',
    'ulp|ff1a4feed862d0422|f6e60000000000000',
    'ulp|f2d505b1cdc81ee0e|f2a10000000000000',
    'ulp|f0c90eb6410a52f53|f0950000000000000',
    'ulp|fd2717b56a2b53af7|f4f30000000000000',
    'ulp|f1d001f305b97a386|f19c0000000000000',
    'ulp|fc2f8e155656ca36f|f3fb0000000000000',
    'ulp|fbfc2e709818cc708|f3c80000000000000',
    'ulp|fb9808ba7b52278d9|f3640000000000000',
    'ulp|fb33dc179ff54d990|f2ff0000000000000',
    'ulp|f03624bd8a3a571c8|f0020000000000000',
    'ulp|f354d78fecb90a0b5|f3200000000000000',
    'ulp|f4b740ffee709f1d6|f4830000000000000',
    'ulp|f7c208e55fde30dd8|f78e0000000000000',
    'ulp|f7f23fae53605e362|f7be0000000000000',
    'ulp|fb85645bdd045b290|f3510000000000000',
    'ulp|fee02d0087ec0f6a6|f6ac0000000000000',
    'ulp|f6e511dc0a0c23f08|f6b10000000000000',
    'ulp|fa437a62294bfac6f|f20f0000000000000',
    'ulp|fd2b78a170e798013|f4f70000000000000',
    'ulp|f1df3d1a860f1a696|f1ab0000000000000',
    'ulp|fe314a5d6f2d2ab27|f5fd0000000000000',
    'ulp|f4043f44717e38c30|f3d00000000000000',
    'ulp|f403ff6413febe670|f3cf0000000000000',
    'ulp|fc02de4a5490904ca|f3ce0000000000000',
    'ulp|f4043582a727be3e2|f3d00000000000000',
    'ulp|f401cc82b2fb31570|f3cd0000000000000',
    'ulp|f4040f5ab93c3d834|f3d00000000000000',
    'ulp|fc0183dba63fcfa40|f3cd0000000000000',
    'ulp|fc012d05ba1d578c0|f3cd0000000000000',
    'ulp|fc0401a40befe576d|f3d00000000000000',
    'ulp|f40352466fd6d2964|f3cf0000000000000',
    'ulp|f403f4bb941142be0|f3cf0000000000000',
    'ulp|fc036a696509c6b1d|f3cf0000000000000',
    'ulp|f402ed903cb356784|f3ce0000000000000',
    'ulp|f404009adeb957f32|f3d00000000000000',
    'ulp|fc03f38a7a72a864c|f3cf0000000000000',
    'ulp|f4027e15b6bf24784|f3ce0000000000000',
    'ulp|fc040e20b8386a6cd|f3d00000000000000',
    'ulp|f401481b3ed5bd370|f3cd0000000000000',
    'ulp|fc03194c4db727218|f3cf0000000000000',
    'ulp|fc0308d444da130ba|f3cf0000000000000',
    'ulp|fc040af171c19eb94|f3d00000000000000',
    'ulp|fc040813ee3423daf|f3d00000000000000',
    'ulp|fc03ce5e44809fb46|f3cf0000000000000',
    'ulp|fc032cab5f042dcaa|f3cf0000000000000',
    'ulp|fc03a496f7a756389|f3cf0000000000000',
    'isnan|f0000000000000000|b0',
    'isnan|f8000000000000000|b0',
    'isnan|f7ff0000000000000|b0',
    'isnan|ffff0000000000000|b0',
    'isnan|nan|b1',
    'isnan|f3ff0000000000000|b0',
    'isnan|fbff0000000000000|b0',
    'isnan|f3fe0000000000000|b0',
    'isnan|fbfe0000000000000|b0',
    'isnan|f4000000000000000|b0',
    'isnan|fc000000000000000|b0',
    'isnan|f3ff8000000000000|b0',
    'isnan|fbff8000000000000|b0',
    'isnan|f4008000000000000|b0',
    'isnan|fc008000000000000|b0',
    'isnan|f4024000000000000|b0',
    'isnan|f4059000000000000|b0',
    'isnan|f408f400000000000|b0',
    'isnan|f0000000000000001|b0',
    'isnan|f8000000000000001|b0',
    'isnan|f0010000000000000|b0',
    'isnan|f8010000000000000|b0',
    'isnan|f7fefffffffffffff|b0',
    'isnan|fffefffffffffffff|b0',
    'isnan|f3bc79ca10c924223|b0',
    'isnan|fbbc79ca10c924223|b0',
    'isnan|f3e45798ee2308c3a|b0',
    'isnan|f4480f0cf064dd592|b0',
    'isnan|fc480f0cf064dd592|b0',
    'isnan|f7e37e43c8800759c|b0',
    'isnan|f400921fb54442d18|b0',
    'isnan|f3ff921fb54442d18|b0',
    'isnan|f3fe921fb54442d18|b0',
    'isnan|f401921fb54442d18|b0',
    'isnan|f402921fb54442d18|b0',
    'isnan|fc00921fb54442d18|b0',
    'isnan|f4005bf0a8b145769|b0',
    'isnan|f40862e42fefa39ef|b0',
    'isnan|f40862e42fefa39f0|b0',
    'isnan|f408633ce8fb9f87d|b0',
    'isnan|f408633ce8fb9f87e|b0',
    'isnan|fc087490a3d70a3d7|b0',
    'isnan|fc08749999999999a|b0',
    'isnan|f408fffffcb923a2a|b0',
    'isnan|f4090000000000000|b0',
    'isnan|fc090c80000000000|b0',
    'isnan|fc090cb999999999a|b0',
    'isnan|fc090cc0000000000|b0',
    'isnan|fc090cc6666666666|b0',
    'isnan|f3fefffffffffffff|b0',
    'isnan|f3ff0000000000001|b0',
    'isnan|fbfefffffffffffff|b0',
    'isnan|f3feb000000000000|b0',
    'isnan|f3fd0000000000000|b0',
    'isnan|f3ff4000000000000|b0',
    'isnan|f4006db6db6db6db7|b0',
    'isnan|f4018000000000000|b0',
    'isnan|f403c000000000000|b0',
    'isnan|f403a800000000000|b0',
    'isnan|f403b333333333333|b0',
    'isnan|f4037000000000000|b0',
    'isnan|f4038000000000000|b0',
    'isnan|f4065600000000000|b0',
    'isnan|f406573fae561f647|b0',
    'isnan|f406573fae561f651|b0',
    'isnan|f4065800000000000|b0',
    'isnan|f4069000000000000|b0',
    'isnan|f4069100000000000|b0',
    'isnan|fc069100000000000|b0',
    'isnan|fc069300000000000|b0',
    'isnan|fc065500000000000|b0',
    'isnan|fc066880000000000|b0',
    'isnan|f0003986b3c0cf469|b0',
    'isnan|f00045080ae75f218|b0',
    'isnan|f8003986b3c0cf469|b0',
    'isnan|f4340000000000000|b0',
    'isnan|fc3e0000000000000|b0',
    'isnan|f43e0000000000000|b0',
    'isnan|f3fe6a0902de00d1b|b0',
    'isnan|f433fffffffffffff|b0',
    'isnan|f4330000000000002|b0',
    'isnan|fc1e65a0bc0000000|b0',
    'isnan|f01d6f337f3f42185|b0',
    'isnan|f8fe277e33b26da8e|b0',
    'isnan|f37666d6f1ad0bf4e|b0',
    'isnan|fab7d2d1f023ca8f0|b0',
    'isnan|fddca9e4adeeee84a|b0',
    'isnan|f19f571e526155188|b0',
    'isnan|ff96f860217b63cce|b0',
    'isnan|f719bf7aeee65ad2d|b0',
    'isnan|fac92e71b256140e3|b0',
    'isnan|f88851b3523a40020|b0',
    'isnan|fff46862c90ca77d9|b0',
    'isnan|f4c3276396a0144e5|b0',
    'isnan|f4bb1027a4b484616|b0',
    'isnan|f86b81752016db64d|b0',
    'isnan|fd1840be33c85ac7e|b0',
    'isnan|f412827f63717a780|b0',
    'isnan|f80004f58d63f3937|b0',
    'isnan|fc880a778e396c8e3|b0',
    'isnan|f4039272e38c8d4bb|b0',
    'isnan|fb2b5523969ac9fd6|b0',
    'isnan|f2be5f945610d221f|b0',
    'isnan|f1da5175b93397af0|b0',
    'isnan|fb4c5769aef6fa23a|b0',
    'isnan|f31d6bcdebec96a3a|b0',
    'isnan|f1363dee9a643665e|b0',
    'isinf|f0000000000000000|b0',
    'isinf|f8000000000000000|b0',
    'isinf|f7ff0000000000000|b1',
    'isinf|ffff0000000000000|b1',
    'isinf|nan|b0',
    'isinf|f3ff0000000000000|b0',
    'isinf|fbff0000000000000|b0',
    'isinf|f3fe0000000000000|b0',
    'isinf|fbfe0000000000000|b0',
    'isinf|f4000000000000000|b0',
    'isinf|fc000000000000000|b0',
    'isinf|f3ff8000000000000|b0',
    'isinf|fbff8000000000000|b0',
    'isinf|f4008000000000000|b0',
    'isinf|fc008000000000000|b0',
    'isinf|f4024000000000000|b0',
    'isinf|f4059000000000000|b0',
    'isinf|f408f400000000000|b0',
    'isinf|f0000000000000001|b0',
    'isinf|f8000000000000001|b0',
    'isinf|f0010000000000000|b0',
    'isinf|f8010000000000000|b0',
    'isinf|f7fefffffffffffff|b0',
    'isinf|fffefffffffffffff|b0',
    'isinf|f3bc79ca10c924223|b0',
    'isinf|fbbc79ca10c924223|b0',
    'isinf|f3e45798ee2308c3a|b0',
    'isinf|f4480f0cf064dd592|b0',
    'isinf|fc480f0cf064dd592|b0',
    'isinf|f7e37e43c8800759c|b0',
    'isinf|f400921fb54442d18|b0',
    'isinf|f3ff921fb54442d18|b0',
    'isinf|f3fe921fb54442d18|b0',
    'isinf|f401921fb54442d18|b0',
    'isinf|f402921fb54442d18|b0',
    'isinf|fc00921fb54442d18|b0',
    'isinf|f4005bf0a8b145769|b0',
    'isinf|f40862e42fefa39ef|b0',
    'isinf|f40862e42fefa39f0|b0',
    'isinf|f408633ce8fb9f87d|b0',
    'isinf|f408633ce8fb9f87e|b0',
    'isinf|fc087490a3d70a3d7|b0',
    'isinf|fc08749999999999a|b0',
    'isinf|f408fffffcb923a2a|b0',
    'isinf|f4090000000000000|b0',
    'isinf|fc090c80000000000|b0',
    'isinf|fc090cb999999999a|b0',
    'isinf|fc090cc0000000000|b0',
    'isinf|fc090cc6666666666|b0',
    'isinf|f3fefffffffffffff|b0',
    'isinf|f3ff0000000000001|b0',
    'isinf|fbfefffffffffffff|b0',
    'isinf|f3feb000000000000|b0',
    'isinf|f3fd0000000000000|b0',
    'isinf|f3ff4000000000000|b0',
    'isinf|f4006db6db6db6db7|b0',
    'isinf|f4018000000000000|b0',
    'isinf|f403c000000000000|b0',
    'isinf|f403a800000000000|b0',
    'isinf|f403b333333333333|b0',
    'isinf|f4037000000000000|b0',
    'isinf|f4038000000000000|b0',
    'isinf|f4065600000000000|b0',
    'isinf|f406573fae561f647|b0',
    'isinf|f406573fae561f651|b0',
    'isinf|f4065800000000000|b0',
    'isinf|f4069000000000000|b0',
    'isinf|f4069100000000000|b0',
    'isinf|fc069100000000000|b0',
    'isinf|fc069300000000000|b0',
    'isinf|fc065500000000000|b0',
    'isinf|fc066880000000000|b0',
    'isinf|f0003986b3c0cf469|b0',
    'isinf|f00045080ae75f218|b0',
    'isinf|f8003986b3c0cf469|b0',
    'isinf|f4340000000000000|b0',
    'isinf|fc3e0000000000000|b0',
    'isinf|f43e0000000000000|b0',
    'isinf|f3fe6a0902de00d1b|b0',
    'isinf|f433fffffffffffff|b0',
    'isinf|f4330000000000002|b0',
    'isinf|fc1e65a0bc0000000|b0',
    'isinf|f54c5634345293292|b0',
    'isinf|fd660beedb704119c|b0',
    'isinf|f50100dd8df0e990f|b0',
    'isinf|f4334f4de9afc3c3c|b0',
    'isinf|f5892f3227694556f|b0',
    'isinf|f2b9501736cf2d544|b0',
    'isinf|f9887780a81721b63|b0',
    'isinf|f2747f42e630c26cc|b0',
    'isinf|fc484761eaa0f8606|b0',
    'isinf|f6e3ce372644fc804|b0',
    'isinf|f0ca02c3cc0989790|b0',
    'isinf|f71823cea0705eca6|b0',
    'isinf|fb447e3ee44f516af|b0',
    'isinf|fbfc1988282b0b194|b0',
    'isinf|f244662cf058e8350|b0',
    'isinf|f4724be3c9afa11cd|b0',
    'isinf|f04f115597a0e669e|b0',
    'isinf|fea91766002a74e1b|b0',
    'isinf|f40af91354c7e5409|b0',
    'isinf|fe7464ccb88382abc|b0',
    'isinf|f5c1f118da22c4662|b0',
    'isinf|faaea8fccab35bb80|b0',
    'isinf|f483734bd54138c2f|b0',
    'isinf|ff495daa77309ae5f|b0',
    'isinf|f4d1b27804d71135f|b0',
    'isfinite|f0000000000000000|b1',
    'isfinite|f8000000000000000|b1',
    'isfinite|f7ff0000000000000|b0',
    'isfinite|ffff0000000000000|b0',
    'isfinite|nan|b0',
    'isfinite|f3ff0000000000000|b1',
    'isfinite|fbff0000000000000|b1',
    'isfinite|f3fe0000000000000|b1',
    'isfinite|fbfe0000000000000|b1',
    'isfinite|f4000000000000000|b1',
    'isfinite|fc000000000000000|b1',
    'isfinite|f3ff8000000000000|b1',
    'isfinite|fbff8000000000000|b1',
    'isfinite|f4008000000000000|b1',
    'isfinite|fc008000000000000|b1',
    'isfinite|f4024000000000000|b1',
    'isfinite|f4059000000000000|b1',
    'isfinite|f408f400000000000|b1',
    'isfinite|f0000000000000001|b1',
    'isfinite|f8000000000000001|b1',
    'isfinite|f0010000000000000|b1',
    'isfinite|f8010000000000000|b1',
    'isfinite|f7fefffffffffffff|b1',
    'isfinite|fffefffffffffffff|b1',
    'isfinite|f3bc79ca10c924223|b1',
    'isfinite|fbbc79ca10c924223|b1',
    'isfinite|f3e45798ee2308c3a|b1',
    'isfinite|f4480f0cf064dd592|b1',
    'isfinite|fc480f0cf064dd592|b1',
    'isfinite|f7e37e43c8800759c|b1',
    'isfinite|f400921fb54442d18|b1',
    'isfinite|f3ff921fb54442d18|b1',
    'isfinite|f3fe921fb54442d18|b1',
    'isfinite|f401921fb54442d18|b1',
    'isfinite|f402921fb54442d18|b1',
    'isfinite|fc00921fb54442d18|b1',
    'isfinite|f4005bf0a8b145769|b1',
    'isfinite|f40862e42fefa39ef|b1',
    'isfinite|f40862e42fefa39f0|b1',
    'isfinite|f408633ce8fb9f87d|b1',
    'isfinite|f408633ce8fb9f87e|b1',
    'isfinite|fc087490a3d70a3d7|b1',
    'isfinite|fc08749999999999a|b1',
    'isfinite|f408fffffcb923a2a|b1',
    'isfinite|f4090000000000000|b1',
    'isfinite|fc090c80000000000|b1',
    'isfinite|fc090cb999999999a|b1',
    'isfinite|fc090cc0000000000|b1',
    'isfinite|fc090cc6666666666|b1',
    'isfinite|f3fefffffffffffff|b1',
    'isfinite|f3ff0000000000001|b1',
    'isfinite|fbfefffffffffffff|b1',
    'isfinite|f3feb000000000000|b1',
    'isfinite|f3fd0000000000000|b1',
    'isfinite|f3ff4000000000000|b1',
    'isfinite|f4006db6db6db6db7|b1',
    'isfinite|f4018000000000000|b1',
    'isfinite|f403c000000000000|b1',
    'isfinite|f403a800000000000|b1',
    'isfinite|f403b333333333333|b1',
    'isfinite|f4037000000000000|b1',
    'isfinite|f4038000000000000|b1',
    'isfinite|f4065600000000000|b1',
    'isfinite|f406573fae561f647|b1',
    'isfinite|f406573fae561f651|b1',
    'isfinite|f4065800000000000|b1',
    'isfinite|f4069000000000000|b1',
    'isfinite|f4069100000000000|b1',
    'isfinite|fc069100000000000|b1',
    'isfinite|fc069300000000000|b1',
    'isfinite|fc065500000000000|b1',
    'isfinite|fc066880000000000|b1',
    'isfinite|f0003986b3c0cf469|b1',
    'isfinite|f00045080ae75f218|b1',
    'isfinite|f8003986b3c0cf469|b1',
    'isfinite|f4340000000000000|b1',
    'isfinite|fc3e0000000000000|b1',
    'isfinite|f43e0000000000000|b1',
    'isfinite|f3fe6a0902de00d1b|b1',
    'isfinite|f433fffffffffffff|b1',
    'isfinite|f4330000000000002|b1',
    'isfinite|fc1e65a0bc0000000|b1',
    'isfinite|f2a44f9196c81543c|b1',
    'isfinite|fe730c87b2d926552|b1',
    'isfinite|fb4a1d2a66ff8dcc6|b1',
    'isfinite|f3e23d0678ee65fe5|b1',
    'isfinite|f7ec2ededc5deb6fd|b1',
    'isfinite|fbc91eac368f3dd29|b1',
    'isfinite|f631470a4853d4777|b1',
    'isfinite|ff1c258de74f6f21d|b1',
    'isfinite|f39641dd45bb9103a|b1',
    'isfinite|f4db1f6bf4d5b3a60|b1',
    'isfinite|f4860b88c6abbd023|b1',
    'isfinite|faf05d9de82f9ddd0|b1',
    'isfinite|ff3ebea0861204d0d|b1',
    'isfinite|ff6f6dac7e45fbbba|b1',
    'isfinite|ff41cccfe02292a27|b1',
    'isfinite|fa941f369ac5a8426|b1',
    'isfinite|f25a63bcfe875e83a|b1',
    'isfinite|fb0e042d734d434e3|b1',
    'isfinite|fbdadaaedc4a40e16|b1',
    'isfinite|fd06f2c7fd1d554a5|b1',
    'isfinite|fbaece9d05e92fd61|b1',
    'isfinite|f000000888d94e8f8|b1',
    'isfinite|f219e4c6fb5305b89|b1',
    'isfinite|f4c107901b8d3120a|b1',
    'isfinite|fc28e898b18ea1ed3|b1',
    'frexp|f0000000000000000|f0000000000000000 i0',
    'frexp|f8000000000000000|f8000000000000000 i0',
    'frexp|f7ff0000000000000|f7ff0000000000000 i0',
    'frexp|ffff0000000000000|ffff0000000000000 i0',
    'frexp|nan|nan i0',
    'frexp|f3ff0000000000000|f3fe0000000000000 i1',
    'frexp|fbff0000000000000|fbfe0000000000000 i1',
    'frexp|f3fe0000000000000|f3fe0000000000000 i0',
    'frexp|fbfe0000000000000|fbfe0000000000000 i0',
    'frexp|f4000000000000000|f3fe0000000000000 i2',
    'frexp|fc000000000000000|fbfe0000000000000 i2',
    'frexp|f3ff8000000000000|f3fe8000000000000 i1',
    'frexp|fbff8000000000000|fbfe8000000000000 i1',
    'frexp|f4008000000000000|f3fe8000000000000 i2',
    'frexp|fc008000000000000|fbfe8000000000000 i2',
    'frexp|f4024000000000000|f3fe4000000000000 i4',
    'frexp|f4059000000000000|f3fe9000000000000 i7',
    'frexp|f408f400000000000|f3fef400000000000 i10',
    'frexp|f0000000000000001|f3fe0000000000000 i-1073',
    'frexp|f8000000000000001|fbfe0000000000000 i-1073',
    'frexp|f0010000000000000|f3fe0000000000000 i-1021',
    'frexp|f8010000000000000|fbfe0000000000000 i-1021',
    'frexp|f7fefffffffffffff|f3fefffffffffffff i1024',
    'frexp|fffefffffffffffff|fbfefffffffffffff i1024',
    'frexp|f3bc79ca10c924223|f3fe79ca10c924223 i-66',
    'frexp|fbbc79ca10c924223|fbfe79ca10c924223 i-66',
    'frexp|f3e45798ee2308c3a|f3fe5798ee2308c3a i-26',
    'frexp|f4480f0cf064dd592|f3fe0f0cf064dd592 i74',
    'frexp|fc480f0cf064dd592|fbfe0f0cf064dd592 i74',
    'frexp|f7e37e43c8800759c|f3fe7e43c8800759c i997',
    'frexp|f400921fb54442d18|f3fe921fb54442d18 i2',
    'frexp|f3ff921fb54442d18|f3fe921fb54442d18 i1',
    'frexp|f3fe921fb54442d18|f3fe921fb54442d18 i0',
    'frexp|f401921fb54442d18|f3fe921fb54442d18 i3',
    'frexp|f402921fb54442d18|f3fe921fb54442d18 i4',
    'frexp|fc00921fb54442d18|fbfe921fb54442d18 i2',
    'frexp|f4005bf0a8b145769|f3fe5bf0a8b145769 i2',
    'frexp|f40862e42fefa39ef|f3fe62e42fefa39ef i10',
    'frexp|f40862e42fefa39f0|f3fe62e42fefa39f0 i10',
    'frexp|f408633ce8fb9f87d|f3fe633ce8fb9f87d i10',
    'frexp|f408633ce8fb9f87e|f3fe633ce8fb9f87e i10',
    'frexp|fc087490a3d70a3d7|fbfe7490a3d70a3d7 i10',
    'frexp|fc08749999999999a|fbfe749999999999a i10',
    'frexp|f408fffffcb923a2a|f3fefffffcb923a2a i10',
    'frexp|f4090000000000000|f3fe0000000000000 i11',
    'frexp|fc090c80000000000|fbfe0c80000000000 i11',
    'frexp|fc090cb999999999a|fbfe0cb999999999a i11',
    'frexp|fc090cc0000000000|fbfe0cc0000000000 i11',
    'frexp|fc090cc6666666666|fbfe0cc6666666666 i11',
    'frexp|f3fefffffffffffff|f3fefffffffffffff i0',
    'frexp|f3ff0000000000001|f3fe0000000000001 i1',
    'frexp|fbfefffffffffffff|fbfefffffffffffff i0',
    'frexp|f3feb000000000000|f3feb000000000000 i0',
    'frexp|f3fd0000000000000|f3fe0000000000000 i-1',
    'frexp|f3ff4000000000000|f3fe4000000000000 i1',
    'frexp|f4006db6db6db6db7|f3fe6db6db6db6db7 i2',
    'frexp|f4018000000000000|f3fe8000000000000 i3',
    'frexp|f403c000000000000|f3fec000000000000 i5',
    'frexp|f403a800000000000|f3fea800000000000 i5',
    'frexp|f403b333333333333|f3feb333333333333 i5',
    'frexp|f4037000000000000|f3fe7000000000000 i5',
    'frexp|f4038000000000000|f3fe8000000000000 i5',
    'frexp|f4065600000000000|f3fe5600000000000 i8',
    'frexp|f406573fae561f647|f3fe573fae561f647 i8',
    'frexp|f406573fae561f651|f3fe573fae561f651 i8',
    'frexp|f4065800000000000|f3fe5800000000000 i8',
    'frexp|f4069000000000000|f3fe9000000000000 i8',
    'frexp|f4069100000000000|f3fe9100000000000 i8',
    'frexp|fc069100000000000|fbfe9100000000000 i8',
    'frexp|fc069300000000000|fbfe9300000000000 i8',
    'frexp|fc065500000000000|fbfe5500000000000 i8',
    'frexp|fc066880000000000|fbfe6880000000000 i8',
    'frexp|f0003986b3c0cf469|f3fecc359e067a348 i-1024',
    'frexp|f00045080ae75f218|f3fe14202b9d7c860 i-1023',
    'frexp|f8003986b3c0cf469|fbfecc359e067a348 i-1024',
    'frexp|f4340000000000000|f3fe0000000000000 i54',
    'frexp|fc3e0000000000000|fbfe0000000000000 i64',
    'frexp|f43e0000000000000|f3fe0000000000000 i64',
    'frexp|f3fe6a0902de00d1b|f3fe6a0902de00d1b i0',
    'frexp|f433fffffffffffff|f3fefffffffffffff i53',
    'frexp|f4330000000000002|f3fe0000000000002 i53',
    'frexp|fc1e65a0bc0000000|fbfe65a0bc0000000 i32',
    'frexp|f5103de779bcfd88e|f3fe3de779bcfd88e i274',
    'frexp|fcd90b4e2a049939d|fbfe0b4e2a049939d i219',
    'frexp|f6744be62156266dc|f3fe4be62156266dc i630',
    'frexp|f1cb7acb1c515c4f0|f3fe7acb1c515c4f0 i-563',
    'frexp|ffbe5ec8fc5a1ef3d|fbfe5ec8fc5a1ef3d i960',
    'frexp|fc9a7d406d4ae2943|fbfe7d406d4ae2943 i156',
    'frexp|f9a708ebea91a2b09|fbfe08ebea91a2b09 i-599',
    'frexp|ffeb3c255b25dcdba|fbfe3c255b25dcdba i1005',
    'frexp|f1bb5499a75862625|f3fe5499a75862625 i-579',
    'frexp|fd9eb70064e7ca896|fbfeb70064e7ca896 i416',
    'frexp|fb6292b01beefe050|fbfe92b01beefe050 i-156',
    'frexp|f0361fcc3881ac162|f3fe1fcc3881ac162 i-968',
    'frexp|fad267be09ee2f0f4|fbfe67be09ee2f0f4 i-300',
    'frexp|ffdb7bcd83e3f1242|fbfe7bcd83e3f1242 i989',
    'frexp|f8bbb745b7a1f2a39|fbfeb745b7a1f2a39 i-835',
    'frexp|ff9bf9a7d6760c627|fbfef9a7d6760c627 i925',
    'frexp|f51d09b366467c0b4|f3fe09b366467c0b4 i287',
    'frexp|f22035d3981d5a097|f3fe35d3981d5a097 i-478',
    'frexp|fbb31ea995637b938|fbfe1ea995637b938 i-75',
    'frexp|f02534c1b9a928a7b|f3fe34c1b9a928a7b i-985',
    'frexp|f87cb89e87b79eee1|fbfeb89e87b79eee1 i-898',
    'frexp|fb854914a2f2afa56|fbfe4914a2f2afa56 i-121',
    'frexp|fc150742e7ecb8313|fbfe0742e7ecb8313 i23',
    'frexp|f455c0d8fa7ee233e|f3fec0d8fa7ee233e i87',
    'frexp|fa897a3da2b46ec5c|fbfe7a3da2b46ec5c i-373',
    'frexp|f4012f3191d9c5ee0|f3fe2f3191d9c5ee0 i3',
    'frexp|f403eabacfaa898ec|f3feeabacfaa898ec i5',
    'frexp|f403e1b3b53dc4b9c|f3fee1b3b53dc4b9c i5',
    'frexp|f40309cf073fd4c20|f3fe09cf073fd4c20 i5',
    'frexp|fc03402f37cc3f170|fbfe402f37cc3f170 i5',
    'frexp|fc01dce4e6d30a5e0|fbfedce4e6d30a5e0 i3',
    'frexp|f3ff2ba77693342a0|f3fe2ba77693342a0 i1',
    'frexp|fc01ac0db25b72038|fbfeac0db25b72038 i3',
    'frexp|f403fca4dee8798f4|f3fefca4dee8798f4 i5',
    'frexp|fc03d18775b2115ec|fbfed18775b2115ec i5',
    'frexp|fc035a233f30a5d6e|fbfe5a233f30a5d6e i5',
    'frexp|fc03bc968e9c44580|fbfebc968e9c44580 i5',
    'frexp|f4017c5932ab2bc48|f3fe7c5932ab2bc48 i3',
    'frexp|f403498a0332cbbfc|f3fe498a0332cbbfc i5',
    'frexp|fc00e70bd2300ba40|fbfee70bd2300ba40 i2',
    'frexp|fc02e0f092808c744|fbfee0f092808c744 i4',
    'frexp|f40196857b6279068|f3fe96857b6279068 i3',
    'frexp|fc037c335d0449768|fbfe7c335d0449768 i5',
    'frexp|fc005e22bc04a1be0|fbfe5e22bc04a1be0 i2',
    'frexp|fc03b3fcbe9d0be86|fbfeb3fcbe9d0be86 i5',
    'frexp|fc02e68e42a926924|fbfee68e42a926924 i4',
    'frexp|fc04156fcf507ba1e|fbfe156fcf507ba1e i6',
    'frexp|fc0426e2e915dba7a|fbfe26e2e915dba7a i6',
    'frexp|fc0322fa4d508d090|fbfe22fa4d508d090 i5',
    'frexp|f40411cb8ddcc35da|f3fe11cb8ddcc35da i6',
    'modf|f0000000000000000|f0000000000000000 f0000000000000000',
    'modf|f8000000000000000|f8000000000000000 f8000000000000000',
    'modf|f7ff0000000000000|f0000000000000000 f7ff0000000000000',
    'modf|ffff0000000000000|f8000000000000000 ffff0000000000000',
    'modf|nan|nan nan',
    'modf|f3ff0000000000000|f0000000000000000 f3ff0000000000000',
    'modf|fbff0000000000000|f8000000000000000 fbff0000000000000',
    'modf|f3fe0000000000000|f3fe0000000000000 f0000000000000000',
    'modf|fbfe0000000000000|fbfe0000000000000 f8000000000000000',
    'modf|f4000000000000000|f0000000000000000 f4000000000000000',
    'modf|fc000000000000000|f8000000000000000 fc000000000000000',
    'modf|f3ff8000000000000|f3fe0000000000000 f3ff0000000000000',
    'modf|fbff8000000000000|fbfe0000000000000 fbff0000000000000',
    'modf|f4008000000000000|f0000000000000000 f4008000000000000',
    'modf|fc008000000000000|f8000000000000000 fc008000000000000',
    'modf|f4024000000000000|f0000000000000000 f4024000000000000',
    'modf|f4059000000000000|f0000000000000000 f4059000000000000',
    'modf|f408f400000000000|f0000000000000000 f408f400000000000',
    'modf|f0000000000000001|f0000000000000001 f0000000000000000',
    'modf|f8000000000000001|f8000000000000001 f8000000000000000',
    'modf|f0010000000000000|f0010000000000000 f0000000000000000',
    'modf|f8010000000000000|f8010000000000000 f8000000000000000',
    'modf|f7fefffffffffffff|f0000000000000000 f7fefffffffffffff',
    'modf|fffefffffffffffff|f8000000000000000 fffefffffffffffff',
    'modf|f3bc79ca10c924223|f3bc79ca10c924223 f0000000000000000',
    'modf|fbbc79ca10c924223|fbbc79ca10c924223 f8000000000000000',
    'modf|f3e45798ee2308c3a|f3e45798ee2308c3a f0000000000000000',
    'modf|f4480f0cf064dd592|f0000000000000000 f4480f0cf064dd592',
    'modf|fc480f0cf064dd592|f8000000000000000 fc480f0cf064dd592',
    'modf|f7e37e43c8800759c|f0000000000000000 f7e37e43c8800759c',
    'modf|f400921fb54442d18|f3fc21fb54442d180 f4008000000000000',
    'modf|f3ff921fb54442d18|f3fe243f6a8885a30 f3ff0000000000000',
    'modf|f3fe921fb54442d18|f3fe921fb54442d18 f0000000000000000',
    'modf|f401921fb54442d18|f3fd21fb54442d180 f4018000000000000',
    'modf|f402921fb54442d18|f3fe21fb54442d180 f4028000000000000',
    'modf|fc00921fb54442d18|fbfc21fb54442d180 fc008000000000000',
    'modf|f4005bf0a8b145769|f3fe6fc2a2c515da4 f4000000000000000',
    'modf|f40862e42fefa39ef|f3fe90bfbe8e7bc00 f4086280000000000',
    'modf|f40862e42fefa39f0|f3fe90bfbe8e7c000 f4086280000000000',
    'modf|f408633ce8fb9f87d|f3fde747dcfc3e800 f4086300000000000',
    'modf|f408633ce8fb9f87e|f3fde747dcfc3f000 f4086300000000000',
    'modf|fc087490a3d70a3d7|fbfc0a3d70a3d7000 fc087480000000000',
    'modf|fc08749999999999a|fbfc999999999a000 fc087480000000000',
    'modf|f408fffffcb923a2a|f3fefff2e48e8a800 f408ff80000000000',
    'modf|f4090000000000000|f0000000000000000 f4090000000000000',
    'modf|fc090c80000000000|f8000000000000000 fc090c80000000000',
    'modf|fc090cb999999999a|fbfecccccccccd000 fc090c80000000000',
    'modf|fc090cc0000000000|f8000000000000000 fc090cc0000000000',
    'modf|fc090cc6666666666|fbfb9999999998000 fc090cc0000000000',
    'modf|f3fefffffffffffff|f3fefffffffffffff f0000000000000000',
    'modf|f3ff0000000000001|f3cb0000000000000 f3ff0000000000000',
    'modf|fbfefffffffffffff|fbfefffffffffffff f8000000000000000',
    'modf|f3feb000000000000|f3feb000000000000 f0000000000000000',
    'modf|f3fd0000000000000|f3fd0000000000000 f0000000000000000',
    'modf|f3ff4000000000000|f3fd0000000000000 f3ff0000000000000',
    'modf|f4006db6db6db6db7|f3feb6db6db6db6dc f4000000000000000',
    'modf|f4018000000000000|f0000000000000000 f4018000000000000',
    'modf|f403c000000000000|f0000000000000000 f403c000000000000',
    'modf|f403a800000000000|f3fe0000000000000 f403a000000000000',
    'modf|f403b333333333333|f3fc9999999999980 f403b000000000000',
    'modf|f4037000000000000|f0000000000000000 f4037000000000000',
    'modf|f4038000000000000|f0000000000000000 f4038000000000000',
    'modf|f4065600000000000|f0000000000000000 f4065600000000000',
    'modf|f406573fae561f647|f3fe3fae561f64700 f4065600000000000',
    'modf|f406573fae561f651|f3fe3fae561f65100 f4065600000000000',
    'modf|f4065800000000000|f0000000000000000 f4065800000000000',
    'modf|f4069000000000000|f0000000000000000 f4069000000000000',
    'modf|f4069100000000000|f3fe0000000000000 f4069000000000000',
    'modf|fc069100000000000|fbfe0000000000000 fc069000000000000',
    'modf|fc069300000000000|fbfe0000000000000 fc069200000000000',
    'modf|fc065500000000000|fbfe0000000000000 fc065400000000000',
    'modf|fc066880000000000|fbfd0000000000000 fc066800000000000',
    'modf|f0003986b3c0cf469|f0003986b3c0cf469 f0000000000000000',
    'modf|f00045080ae75f218|f00045080ae75f218 f0000000000000000',
    'modf|f8003986b3c0cf469|f8003986b3c0cf469 f8000000000000000',
    'modf|f4340000000000000|f0000000000000000 f4340000000000000',
    'modf|fc3e0000000000000|f8000000000000000 fc3e0000000000000',
    'modf|f43e0000000000000|f0000000000000000 f43e0000000000000',
    'modf|f3fe6a0902de00d1b|f3fe6a0902de00d1b f0000000000000000',
    'modf|f433fffffffffffff|f0000000000000000 f433fffffffffffff',
    'modf|f4330000000000002|f0000000000000000 f4330000000000002',
    'modf|fc1e65a0bc0000000|f8000000000000000 fc1e65a0bc0000000',
    'modf|fb5213eed779cfec8|fb5213eed779cfec8 f8000000000000000',
    'modf|f8a23179e18a83cde|f8a23179e18a83cde f8000000000000000',
    'modf|fbb68e5e48ddab591|fbb68e5e48ddab591 f8000000000000000',
    'modf|fc2912898900fe07e|fbfbf800000000000 fc2912898900fe000',
    'modf|f25827c8bcd12c98d|f25827c8bcd12c98d f0000000000000000',
    'modf|f7957804cbbde2bbc|f0000000000000000 f7957804cbbde2bbc',
    'modf|fb0a8a5f0f61f2c3e|fb0a8a5f0f61f2c3e f8000000000000000',
    'modf|f490484ec4df7d452|f0000000000000000 f490484ec4df7d452',
    'modf|f8000000000d97b2f|f8000000000d97b2f f8000000000000000',
    'modf|fdca1b5d9c821edfe|f8000000000000000 fdca1b5d9c821edfe',
    'modf|fe610f6ecaec30959|f8000000000000000 fe610f6ecaec30959',
    'modf|f8ae1dfcc7340f05c|f8ae1dfcc7340f05c f8000000000000000',
    'modf|f72858810cd66e90b|f0000000000000000 f72858810cd66e90b',
    'modf|f800000000a5b7db5|f800000000a5b7db5 f8000000000000000',
    'modf|f97b7c080c99e7388|f97b7c080c99e7388 f8000000000000000',
    'modf|fa939048906330445|fa939048906330445 f8000000000000000',
    'modf|f549813d0dc2d9655|f0000000000000000 f549813d0dc2d9655',
    'modf|f81f334bdcf95f376|f81f334bdcf95f376 f8000000000000000',
    'modf|fc8a6b5c5e46c4a0f|f8000000000000000 fc8a6b5c5e46c4a0f',
    'modf|f4534489682e5b623|f0000000000000000 f4534489682e5b623',
    'modf|fde5df4dc11191ca3|f8000000000000000 fde5df4dc11191ca3',
    'modf|f95f2f30e9d072a50|f95f2f30e9d072a50 f8000000000000000',
    'modf|f157136133b45eda3|f157136133b45eda3 f0000000000000000',
    'modf|f545b7c507b9007c6|f0000000000000000 f545b7c507b9007c6',
    'modf|f8392e540da05fd58|f8392e540da05fd58 f8000000000000000',
    'modf|fc122f6d83af24804|fbfbd792402000000 fc122f6d800000000',
    'modf|fc128a85ce1e9a5b3|fbfdc3d34b6600000 fc128a85c00000000',
    'modf|fc12af5e4b63bba04|fbfd6c77740800000 fc12af5e400000000',
    'modf|f41210e93459eb6fe|f3fe459eb6fe00000 f41210e9200000000',
    'modf|fc1244771dd06018e|fbfedd06018e00000 fc124477000000000',
    'modf|fc10a034acec74ffc|fbfd6763a7fe00000 fc10a034800000000',
    'modf|f410726e2b8e64d10|f3fd5c73268800000 f410726e000000000',
    'modf|f41118f8ad3c86e2c|f3fe69e4371600000 f41118f8800000000',
    'modf|fc129d1567e62eda9|fbfcf98bb6a400000 fc129d15600000000',
    'modf|f412cd80a0ce37552|f3f99c6eaa4000000 f412cd80a00000000',
    'modf|f411a1ec1d20dc298|f3fdd20dc29800000 f411a1ec000000000',
    'modf|fc12830c1befeeeb7|fbfebefeeeb700000 fc12830c000000000',
    'modf|f41129578609d1d8c|f3fb8274763000000 f4112957800000000',
    'modf|fc1245aa15b653812|fbfe5b65381200000 fc1245aa000000000',
    'modf|fc11ee7ab370eb527|fbfe9b875a9380000 fc11ee7a800000000',
    'modf|f41164b7afba293b0|f3fe7dd149d800000 f41164b7800000000',
    'modf|f412c36b6cdb6e352|f3fd9b6dc6a400000 f412c36b600000000',
    'modf|fc1202e65b575a54d|fbfeb575a54d00000 fc1202e6400000000',
    'modf|f412c7f52a5e7e500|f3fd4bcfca0000000 f412c7f5200000000',
    'modf|f4124e412f520d94a|f3fdea41b29400000 f4124e41200000000',
    'modf|fc12e5572cd9e956e|fbfd9b3d2adc00000 fc12e557200000000',
    'modf|f41221b34358c43f2|f3fbac621f9000000 f41221b3400000000',
    'modf|f412dd817e4bc3de6|f3fee4bc3de600000 f412dd81600000000',
    'modf|f41226403ac89d7ce|f3feac89d7ce00000 f4122640200000000',
    'modf|fc12dd05ad056e217|fbfda0adc42e00000 fc12dd05a00000000',
    'ceil|f0000000000000000|i0',
    'ceil|f8000000000000000|i0',
    'ceil|f7ff0000000000000|!OverflowError:cannot convert float infinit' +
    'y to integer',
    'ceil|ffff0000000000000|!OverflowError:cannot convert float infinit' +
    'y to integer',
    'ceil|nan|!ValueError:cannot convert float NaN to integer',
    'ceil|f3ff0000000000000|i1',
    'ceil|fbff0000000000000|i-1',
    'ceil|f3fe0000000000000|i1',
    'ceil|fbfe0000000000000|i0',
    'ceil|f4000000000000000|i2',
    'ceil|fc000000000000000|i-2',
    'ceil|f3ff8000000000000|i2',
    'ceil|fbff8000000000000|i-1',
    'ceil|f4008000000000000|i3',
    'ceil|fc008000000000000|i-3',
    'ceil|f4024000000000000|i10',
    'ceil|f4059000000000000|i100',
    'ceil|f408f400000000000|i1000',
    'ceil|f0000000000000001|i1',
    'ceil|f8000000000000001|i0',
    'ceil|f0010000000000000|i1',
    'ceil|f8010000000000000|i0',
    'ceil|f7fefffffffffffff|i179769313486231570814527423731704356798070' +
    '567525844996598917476803157260780028538760589558632766878171540458' +
    '953514382464234321326889464182768467546703537516986049910576551282' +
    '076245490090389328944075868508455133942304583236903222948165808559' +
    '332123348274797826204144723168738177180919299881250404026184124858' +
    '368',
    'ceil|fffefffffffffffff|i-17976931348623157081452742373170435679807' +
    '056752584499659891747680315726078002853876058955863276687817154045' +
    '895351438246423432132688946418276846754670353751698604991057655128' +
    '207624549009038932894407586850845513394230458323690322294816580855' +
    '933212334827479782620414472316873817718091929988125040402618412485' +
    '8368',
    'ceil|f3bc79ca10c924223|i1',
    'ceil|fbbc79ca10c924223|i0',
    'ceil|f3e45798ee2308c3a|i1',
    'ceil|f4480f0cf064dd592|i10000000000000000000000',
    'ceil|fc480f0cf064dd592|i-10000000000000000000000',
    'ceil|f7e37e43c8800759c|i100000000000000005250476025520442024870446' +
    '858110815915491585411551180245798890819578637137508044786404370444' +
    '383288387817694252323536043057564479218478670698284838720092657580' +
    '373783023379478809005936895323497079994508111903896764088007465274' +
    '2780142494579258788820056842838115669472196386865459400540160',
    'ceil|f400921fb54442d18|i4',
    'ceil|f3ff921fb54442d18|i2',
    'ceil|f3fe921fb54442d18|i1',
    'ceil|f401921fb54442d18|i7',
    'ceil|f402921fb54442d18|i13',
    'ceil|fc00921fb54442d18|i-3',
    'ceil|f4005bf0a8b145769|i3',
    'ceil|f40862e42fefa39ef|i710',
    'ceil|f40862e42fefa39f0|i710',
    'ceil|f408633ce8fb9f87d|i711',
    'ceil|f408633ce8fb9f87e|i711',
    'ceil|fc087490a3d70a3d7|i-745',
    'ceil|fc08749999999999a|i-745',
    'ceil|f408fffffcb923a2a|i1024',
    'ceil|f4090000000000000|i1024',
    'ceil|fc090c80000000000|i-1074',
    'ceil|fc090cb999999999a|i-1074',
    'ceil|fc090cc0000000000|i-1075',
    'ceil|fc090cc6666666666|i-1075',
    'ceil|f3fefffffffffffff|i1',
    'ceil|f3ff0000000000001|i2',
    'ceil|fbfefffffffffffff|i0',
    'ceil|f3feb000000000000|i1',
    'ceil|f3fd0000000000000|i1',
    'ceil|f3ff4000000000000|i2',
    'ceil|f4006db6db6db6db7|i3',
    'ceil|f4018000000000000|i6',
    'ceil|f403c000000000000|i28',
    'ceil|f403a800000000000|i27',
    'ceil|f403b333333333333|i28',
    'ceil|f4037000000000000|i23',
    'ceil|f4038000000000000|i24',
    'ceil|f4065600000000000|i171',
    'ceil|f406573fae561f647|i172',
    'ceil|f406573fae561f651|i172',
    'ceil|f4065800000000000|i172',
    'ceil|f4069000000000000|i200',
    'ceil|f4069100000000000|i201',
    'ceil|fc069100000000000|i-200',
    'ceil|fc069300000000000|i-201',
    'ceil|fc065500000000000|i-170',
    'ceil|fc066880000000000|i-180',
    'ceil|f0003986b3c0cf469|i1',
    'ceil|f00045080ae75f218|i1',
    'ceil|f8003986b3c0cf469|i0',
    'ceil|f4340000000000000|i9007199254740992',
    'ceil|fc3e0000000000000|i-9223372036854775808',
    'ceil|f43e0000000000000|i9223372036854775808',
    'ceil|f3fe6a0902de00d1b|i1',
    'ceil|f433fffffffffffff|i9007199254740991',
    'ceil|f4330000000000002|i4503599627370498',
    'ceil|fc1e65a0bc0000000|i-3000000000',
    'ceil|f4013a08c3e23e438|i5',
    'ceil|f3fe428d8514c9b00|i1',
    'ceil|fc0429cf2e36ab436|i-37',
    'ceil|f40245953a253728c|i11',
    'ceil|fc03fe220db8e4736|i-31',
    'ceil|f40438ee4bbac878c|i40',
    'ceil|fc03c6c59ad145680|i-28',
    'ceil|f404291e780ba95bc|i38',
    'ceil|f402b474eced61864|i14',
    'ceil|fc033483493de1c55|i-19',
    'ceil|fc036269bf2a70ed9|i-22',
    'ceil|fc00e718af1f830c0|i-3',
    'ceil|fc03015f90da08963|i-16',
    'ceil|fc02acafa17d1cb44|i-13',
    'ceil|fc04090e21c0cbc44|i-33',
    'ceil|f403387e0850ed81a|i20',
    'ceil|f402bfbefda5525a8|i14',
    'ceil|fc0355541218a7b82|i-21',
    'ceil|f4040e6f5f77ed786|i34',
    'ceil|fc012baf2106c6370|i-4',
    'ceil|fc015c6a737f68fa8|i-5',
    'ceil|fbff299f2364228e0|i-1',
    'ceil|f40427d349503a786|i37',
    'ceil|fc0431683f9bff02c|i-38',
    'ceil|fc0314d719eea6889|i-17',
    'ceil|fc10dad472267415c|i-243112',
    'ceil|fc11004bb4e29962c|i-262446',
    'ceil|f4104db9073a95c80|i170867',
    'ceil|fc10d507d714c329c|i-240143',
    'ceil|f4129e3374c3aa71c|i848284',
    'ceil|f412b1616d043421a|i887564',
    'ceil|fc0e60b4974f06a30|i-45146',
    'ceil|fc11e30eb8aba20bb|i-494650',
    'ceil|f412e2db5dec35242|i988891',
    'ceil|f412ace24df9313fc|i878355',
    'ceil|fc117852ca61cc946|i-385355',
    'ceil|f411979d87e252e5c|i417399',
    'ceil|fc109dfcebcd6de58|i-211961',
    'ceil|fc11a358d3990f850|i-429411',
    'ceil|f41238f7027fd4998|i640953',
    'ceil|fc0ec18626ce0d3c0|i-57539',
    'ceil|f410689cafd425080|i184634',
    'ceil|fc0cf0076c8cc3340|i-15872',
    'ceil|fc12b5fea7e7cf092|i-897013',
    'ceil|f41101bf78e8c47ac|i263934',
    'ceil|fc117b86b210880fa|i-388634',
    'ceil|f40ebc743a12d9560|i56891',
    'ceil|f412d00bfc7b07dc4|i950368',
    'ceil|f4115f4c19f221800|i359729',
    'ceil|f41200c0d9922140c|i525831',
    'ceil|f42c03ba7010c158d|i35696781957164',
    'ceil|f054725e77bfe47ab|i1',
    'ceil|f53a31ecd598c488f|i797671045743173420137495966879068047254616' +
    '90823184782420176028241210467932593898875398079381504',
    'ceil|f11217cb57945994c|i1',
    'ceil|f44d5816f95cbbae9|i406229466729937819926528',
    'ceil|f4ef569505be7bffe|i236441488757796260902571025292999103951158' +
    '8045911112525940503256653365248',
    'ceil|f443494bd8f647f2e|i379652761824195903488',
    'ceil|f7a562bb2a573444c|i201221910742159125400165117447717387177222' +
    '491647758428206606561033196153071737327520529992079276565539348908' +
    '723306307909949870879956881183029157756576336071590015889548778537' +
    '425428256821900132755245112609202879095188065212468708261061180963' +
    '388703665755847521112933265863872408977408',
    'ceil|f29c62282250737a8|i1',
    'ceil|f5ef6f38174084d0f|i293469621260997881845464055437500036479750' +
    '515926153124504374810383992686818316242340952667922924243136719177' +
    '499739163116757260156180500954497501102080',
    'ceil|f547cf69407cd31d3|i989840187880943791561653710509055866949859' +
    '482949677116245735652246269123127910729472342375775862784',
    'ceil|f53c0777d7b027616|i274787363526204744204516548541128344690537' +
    '295822750263281324326839053032291533856811497784606720',
    'ceil|f4d385038128a5568|i100019343597735812102388323388873879610604' +
    '63568059242019679109120',
    'ceil|f0d54e7cc55026483|i1',
    'ceil|f1fa76e3d3257c9bc|i1',
    'ceil|f42d41fe69eff7ba7|i88508982885871',
    'ceil|f6553165226f0f32d|i123754056865738349335248164407526092407693' +
    '169789891667398452859504548298819585300313358536947768972372860107' +
    '787681388205010283022413591657490700360268133848425903219578599781' +
    '2760576',
    'ceil|f2034dfebe282e922|i1',
    'ceil|f59f45eb05af4c19e|i215450075919813261267531774869521521392860' +
    '357132579286437374363468106552220281200605861493225278814659991098' +
    '565943264228147200',
    'ceil|f49a391f2759d1ef2|i558627769472608898162765208026002718966373' +
    '41696',
    'ceil|f29c16fd080bcd78a|i1',
    'ceil|f7e16d08d35317d19|i238731433964710318437771855113745358635794' +
    '898878682197555663533108413117407767770397798646934399251625864040' +
    '467130945022517718216903344956990459748477918289435584420303713779' +
    '738050044930163375651988463317852865663374199760725150977548285337' +
    '533312324216595195419613322608200121004079583581007146647552',
    'ceil|f7d465881f92aff14|i285430496878298717492681133745064576878702' +
    '571439992060319416007305509605631675506596198090474073637874583118' +
    '327325636643248330863293115421514351592272896482746428677736711547' +
    '466018282433199159440340523149236610472801895011818355955425272312' +
    '39035820748211790243446961925193434442943233842479104000',
    'ceil|f33e36e033ff57952|i1',
    'ceil|f54b151f41111ef12|i947086694923803802205701998078918107730025' +
    '6956595829742614977703819110472493298317965290069838266368',
    'floor|f0000000000000000|i0',
    'floor|f8000000000000000|i0',
    'floor|f7ff0000000000000|!OverflowError:cannot convert float infini' +
    'ty to integer',
    'floor|ffff0000000000000|!OverflowError:cannot convert float infini' +
    'ty to integer',
    'floor|nan|!ValueError:cannot convert float NaN to integer',
    'floor|f3ff0000000000000|i1',
    'floor|fbff0000000000000|i-1',
    'floor|f3fe0000000000000|i0',
    'floor|fbfe0000000000000|i-1',
    'floor|f4000000000000000|i2',
    'floor|fc000000000000000|i-2',
    'floor|f3ff8000000000000|i1',
    'floor|fbff8000000000000|i-2',
    'floor|f4008000000000000|i3',
    'floor|fc008000000000000|i-3',
    'floor|f4024000000000000|i10',
    'floor|f4059000000000000|i100',
    'floor|f408f400000000000|i1000',
    'floor|f0000000000000001|i0',
    'floor|f8000000000000001|i-1',
    'floor|f0010000000000000|i0',
    'floor|f8010000000000000|i-1',
    'floor|f7fefffffffffffff|i17976931348623157081452742373170435679807' +
    '056752584499659891747680315726078002853876058955863276687817154045' +
    '895351438246423432132688946418276846754670353751698604991057655128' +
    '207624549009038932894407586850845513394230458323690322294816580855' +
    '933212334827479782620414472316873817718091929988125040402618412485' +
    '8368',
    'floor|fffefffffffffffff|i-1797693134862315708145274237317043567980' +
    '705675258449965989174768031572607800285387605895586327668781715404' +
    '589535143824642343213268894641827684675467035375169860499105765512' +
    '820762454900903893289440758685084551339423045832369032229481658085' +
    '593321233482747978262041447231687381771809192998812504040261841248' +
    '58368',
    'floor|f3bc79ca10c924223|i0',
    'floor|fbbc79ca10c924223|i-1',
    'floor|f3e45798ee2308c3a|i0',
    'floor|f4480f0cf064dd592|i10000000000000000000000',
    'floor|fc480f0cf064dd592|i-10000000000000000000000',
    'floor|f7e37e43c8800759c|i10000000000000000525047602552044202487044' +
    '685811081591549158541155118024579889081957863713750804478640437044' +
    '438328838781769425232353604305756447921847867069828483872009265758' +
    '037378302337947880900593689532349707999450811190389676408800746527' +
    '42780142494579258788820056842838115669472196386865459400540160',
    'floor|f400921fb54442d18|i3',
    'floor|f3ff921fb54442d18|i1',
    'floor|f3fe921fb54442d18|i0',
    'floor|f401921fb54442d18|i6',
    'floor|f402921fb54442d18|i12',
    'floor|fc00921fb54442d18|i-4',
    'floor|f4005bf0a8b145769|i2',
    'floor|f40862e42fefa39ef|i709',
    'floor|f40862e42fefa39f0|i709',
    'floor|f408633ce8fb9f87d|i710',
    'floor|f408633ce8fb9f87e|i710',
    'floor|fc087490a3d70a3d7|i-746',
    'floor|fc08749999999999a|i-746',
    'floor|f408fffffcb923a2a|i1023',
    'floor|f4090000000000000|i1024',
    'floor|fc090c80000000000|i-1074',
    'floor|fc090cb999999999a|i-1075',
    'floor|fc090cc0000000000|i-1075',
    'floor|fc090cc6666666666|i-1076',
    'floor|f3fefffffffffffff|i0',
    'floor|f3ff0000000000001|i1',
    'floor|fbfefffffffffffff|i-1',
    'floor|f3feb000000000000|i0',
    'floor|f3fd0000000000000|i0',
    'floor|f3ff4000000000000|i1',
    'floor|f4006db6db6db6db7|i2',
    'floor|f4018000000000000|i6',
    'floor|f403c000000000000|i28',
    'floor|f403a800000000000|i26',
    'floor|f403b333333333333|i27',
    'floor|f4037000000000000|i23',
    'floor|f4038000000000000|i24',
    'floor|f4065600000000000|i171',
    'floor|f406573fae561f647|i171',
    'floor|f406573fae561f651|i171',
    'floor|f4065800000000000|i172',
    'floor|f4069000000000000|i200',
    'floor|f4069100000000000|i200',
    'floor|fc069100000000000|i-201',
    'floor|fc069300000000000|i-202',
    'floor|fc065500000000000|i-171',
    'floor|fc066880000000000|i-181',
    'floor|f0003986b3c0cf469|i0',
    'floor|f00045080ae75f218|i0',
    'floor|f8003986b3c0cf469|i-1',
    'floor|f4340000000000000|i9007199254740992',
    'floor|fc3e0000000000000|i-9223372036854775808',
    'floor|f43e0000000000000|i9223372036854775808',
    'floor|f3fe6a0902de00d1b|i0',
    'floor|f433fffffffffffff|i9007199254740991',
    'floor|f4330000000000002|i4503599627370498',
    'floor|fc1e65a0bc0000000|i-3000000000',
    'floor|f402c967e223b5034|i14',
    'floor|f4038914113a9600c|i24',
    'floor|fc03e8f406626f152|i-31',
    'floor|fc0408cc3efb251b5|i-34',
    'floor|f4003ea214c7a2900|i2',
    'floor|fc0311397465d9de6|i-18',
    'floor|fc04200e0766b421c|i-37',
    'floor|fc0364444de0d1a58|i-23',
    'floor|fc034278924011716|i-21',
    'floor|fc034f4612f441b98|i-21',
    'floor|fc012d8405cda5270|i-5',
    'floor|f40406683735f33c4|i32',
    'floor|f402a13ee08522608|i13',
    'floor|f4030839c8f52bd90|i16',
    'floor|f404234a1bef950be|i36',
    'floor|f403c5415008dec00|i28',
    'floor|fc03f0724f15a436c|i-32',
    'floor|fc03b2802e94e8dce|i-28',
    'floor|f401212f309d52380|i4',
    'floor|fc01c84b433e1f138|i-8',
    'floor|fc03e6df48b2d6ffc|i-31',
    'floor|fc03025c9e538e250|i-17',
    'floor|fc042976f27060be1|i-38',
    'floor|fc003ab1a551e0220|i-3',
    'floor|f403584a09b35ad62|i21',
    'floor|fc126a96b240b3bbf|i-742582',
    'floor|fc12a0723e5d684ee|i-852882',
    'floor|f412ac4b19a04dba6|i877144',
    'floor|f4121c7197ac04ab8|i582540',
    'floor|f41205c4701ff030e|i536099',
    'floor|f41296f30f757aa6a|i833432',
    'floor|f4125a7e2cbb70d74|i709617',
    'floor|f412b572d49e4013a|i895894',
    'floor|fc112f38d72051cc2|i-310500',
    'floor|fc112e48f580ebc2e|i-309540',
    'floor|f40f83d4fc2c8bdc0|i99284',
    'floor|fc114a2fb22e21cee|i-338111',
    'floor|fc128ef684b41e3fb|i-817077',
    'floor|fc123af8f1d1122f5|i-645064',
    'floor|fc109a94a362bfff4|i-210218',
    'floor|fc12a09dbc1266cd1|i-853230',
    'floor|f411dd9f3a380be14|i489084',
    'floor|f411773fb45eeaab8|i384254',
    'floor|fc1293621cc6d56ab|i-826129',
    'floor|fc12c92ba8dc82337|i-936286',
    'floor|fc129e35c1b3c0ad6|i-848303',
    'floor|f411f3c1cf28c4790|i511751',
    'floor|f411a934c0374bb44|i435411',
    'floor|f411674fbbd88c2e4|i367934',
    'floor|f410131dd06c1c188|i140859',
    'floor|f63e93331ed936cc6|i19477254114869297084331807899024486282927' +
    '683861942637428522345116063468407441053102201846340972035640929854' +
    '962660446306511582000854189335767443466152210974331901259387240448' +
    '0',
    'floor|f12699544a19f3a8e|i0',
    'floor|f31d0e73ffe720457|i0',
    'floor|f5d6b6f858127a9ac|i10454973252761395778766784802495310262752' +
    '165353910887717080348301933558545569208435465641639201010745161824' +
    '780112308675075758732925979286568960',
    'floor|f4c17bb6a022ded63|i37242180042633571031472696256612910601049' +
    '918087091240042496',
    'floor|f6d051b3ce0e0b202|i14551943766961316209725679648746385316705' +
    '711470703206250235009587062225835071559113274447699964757433106171' +
    '727767281057195537617939934663000688150527854863019792708359592508' +
    '608664484639480481073522970218873384465334272',
    'floor|f21b281faddcf8249|i0',
    'floor|f0a47d4154b72f495|i0',
    'floor|f6ca057675d7d32bb|i17604217890177175343557570533992408187212' +
    '038836188048778779628466243408521611417437892121442817828085948466' +
    '214151611252185040200422954744229519119181007321679367396975932025' +
    '9412138954197433864534002555514709100986368',
    'floor|f7ee00b0545619a68|i13752212224983865236937907066574162309225' +
    '368234486392093783185639358557561585638906507920103709858813414577' +
    '412307719778232234700658088587316207653440262073819047540556173701' +
    '052738790961011019237842893244644149261414957810789263749828448768' +
    '81656589118706223171879859531367630659825808848566576461851394048',
    'floor|f4af04c9e3a71e2f2|i97572610477607239272876225301586410862561' +
    '121475231744',
    'floor|f3ad74a34e432db12|i0',
    'floor|f234815625ffe5a4c|i0',
    'floor|f598d69195bf0b353|i24302518909482188651939006215955361142083' +
    '762154971024305188058049091384472819136779069062291079226043427246' +
    '80963925217378304',
    'floor|f54d6bc498402f0f6|i49728231766829421961267882274099123108700' +
    '335982739987461190344087899541007267057797160763481120571392',
    'floor|f0d30f8f54ca45611|i0',
    'floor|f1655f781d8f1fe04|i0',
    'floor|f4aa1dcd36227fc22|i33415961359428684648612554590941166352065' +
    '43577448448',
    'floor|f2f4a21471c4f5ae9|i0',
    'floor|f380014437d847f5a|i0',
    'floor|f6d84a74e7a837d47|i36453680470415807535277624369261552388110' +
    '142986899259127225591804764053624946923003383010344026665042536169' +
    '589064294132590337618659876530141275520241125577255372640536176731' +
    '03948988888640047892001134788221375424032145408',
    'floor|f0083babe4fc40ebe|i0',
    'floor|f6c579bc431970f19|i79477581312174116836649145114815214353421' +
    '519769571801300705396163725741136800041888851728875095364563367701' +
    '924689640026022064274405833871669394188254297833394011180757469180' +
    '29491502159812011772757095741483055579136',
    'floor|f1b67312fbb696e1a|i0',
    'floor|f62d376c0c9a73eb0|i11477491995059789486375633296016711854187' +
    '129719069888548786626802471381358032565821195463382588548327381472' +
    '77194338064910241428847574679959760550241125935016151099637760',
    'trunc|f0000000000000000|i0',
    'trunc|f8000000000000000|i0',
    'trunc|f7ff0000000000000|!OverflowError:cannot convert float infini' +
    'ty to integer',
    'trunc|ffff0000000000000|!OverflowError:cannot convert float infini' +
    'ty to integer',
    'trunc|nan|!ValueError:cannot convert float NaN to integer',
    'trunc|f3ff0000000000000|i1',
    'trunc|fbff0000000000000|i-1',
    'trunc|f3fe0000000000000|i0',
    'trunc|fbfe0000000000000|i0',
    'trunc|f4000000000000000|i2',
    'trunc|fc000000000000000|i-2',
    'trunc|f3ff8000000000000|i1',
    'trunc|fbff8000000000000|i-1',
    'trunc|f4008000000000000|i3',
    'trunc|fc008000000000000|i-3',
    'trunc|f4024000000000000|i10',
    'trunc|f4059000000000000|i100',
    'trunc|f408f400000000000|i1000',
    'trunc|f0000000000000001|i0',
    'trunc|f8000000000000001|i0',
    'trunc|f0010000000000000|i0',
    'trunc|f8010000000000000|i0',
    'trunc|f7fefffffffffffff|i17976931348623157081452742373170435679807' +
    '056752584499659891747680315726078002853876058955863276687817154045' +
    '895351438246423432132688946418276846754670353751698604991057655128' +
    '207624549009038932894407586850845513394230458323690322294816580855' +
    '933212334827479782620414472316873817718091929988125040402618412485' +
    '8368',
    'trunc|fffefffffffffffff|i-1797693134862315708145274237317043567980' +
    '705675258449965989174768031572607800285387605895586327668781715404' +
    '589535143824642343213268894641827684675467035375169860499105765512' +
    '820762454900903893289440758685084551339423045832369032229481658085' +
    '593321233482747978262041447231687381771809192998812504040261841248' +
    '58368',
    'trunc|f3bc79ca10c924223|i0',
    'trunc|fbbc79ca10c924223|i0',
    'trunc|f3e45798ee2308c3a|i0',
    'trunc|f4480f0cf064dd592|i10000000000000000000000',
    'trunc|fc480f0cf064dd592|i-10000000000000000000000',
    'trunc|f7e37e43c8800759c|i10000000000000000525047602552044202487044' +
    '685811081591549158541155118024579889081957863713750804478640437044' +
    '438328838781769425232353604305756447921847867069828483872009265758' +
    '037378302337947880900593689532349707999450811190389676408800746527' +
    '42780142494579258788820056842838115669472196386865459400540160',
    'trunc|f400921fb54442d18|i3',
    'trunc|f3ff921fb54442d18|i1',
    'trunc|f3fe921fb54442d18|i0',
    'trunc|f401921fb54442d18|i6',
    'trunc|f402921fb54442d18|i12',
    'trunc|fc00921fb54442d18|i-3',
    'trunc|f4005bf0a8b145769|i2',
    'trunc|f40862e42fefa39ef|i709',
    'trunc|f40862e42fefa39f0|i709',
    'trunc|f408633ce8fb9f87d|i710',
    'trunc|f408633ce8fb9f87e|i710',
    'trunc|fc087490a3d70a3d7|i-745',
    'trunc|fc08749999999999a|i-745',
    'trunc|f408fffffcb923a2a|i1023',
    'trunc|f4090000000000000|i1024',
    'trunc|fc090c80000000000|i-1074',
    'trunc|fc090cb999999999a|i-1074',
    'trunc|fc090cc0000000000|i-1075',
    'trunc|fc090cc6666666666|i-1075',
    'trunc|f3fefffffffffffff|i0',
    'trunc|f3ff0000000000001|i1',
    'trunc|fbfefffffffffffff|i0',
    'trunc|f3feb000000000000|i0',
    'trunc|f3fd0000000000000|i0',
    'trunc|f3ff4000000000000|i1',
    'trunc|f4006db6db6db6db7|i2',
    'trunc|f4018000000000000|i6',
    'trunc|f403c000000000000|i28',
    'trunc|f403a800000000000|i26',
    'trunc|f403b333333333333|i27',
    'trunc|f4037000000000000|i23',
    'trunc|f4038000000000000|i24',
    'trunc|f4065600000000000|i171',
    'trunc|f406573fae561f647|i171',
    'trunc|f406573fae561f651|i171',
    'trunc|f4065800000000000|i172',
    'trunc|f4069000000000000|i200',
    'trunc|f4069100000000000|i200',
    'trunc|fc069100000000000|i-200',
    'trunc|fc069300000000000|i-201',
    'trunc|fc065500000000000|i-170',
    'trunc|fc066880000000000|i-180',
    'trunc|f0003986b3c0cf469|i0',
    'trunc|f00045080ae75f218|i0',
    'trunc|f8003986b3c0cf469|i0',
    'trunc|f4340000000000000|i9007199254740992',
    'trunc|fc3e0000000000000|i-9223372036854775808',
    'trunc|f43e0000000000000|i9223372036854775808',
    'trunc|f3fe6a0902de00d1b|i0',
    'trunc|f433fffffffffffff|i9007199254740991',
    'trunc|f4330000000000002|i4503599627370498',
    'trunc|fc1e65a0bc0000000|i-3000000000',
    'trunc|fc03add2c93734e2a|i-26',
    'trunc|f4032de86cbdd36dc|i18',
    'trunc|f4024135a35be737c|i10',
    'trunc|fc042546f43869bab|i-36',
    'trunc|fc037994b064b0706|i-23',
    'trunc|fc0246f93db0e88e4|i-10',
    'trunc|fc0097ba2ea685360|i-3',
    'trunc|fc03f261dec7852f4|i-31',
    'trunc|f403897ce38d6c8f8|i24',
    'trunc|fc0382cf4e2487738|i-24',
    'trunc|fc0412b051da8ff3f|i-34',
    'trunc|fc04175d7286a2790|i-34',
    'trunc|f40390e7760d5e56c|i25',
    'trunc|f4032f0503b65a88c|i18',
    'trunc|f40438e953cfc1f9c|i39',
    'trunc|fc0229404be791b60|i-9',
    'trunc|fc02ae79361d1af60|i-13',
    'trunc|fc02287a94b01366c|i-9',
    'trunc|fc0428a88c4c1a5f0|i-37',
    'trunc|f403d7bd691b1d940|i29',
    'trunc|f403b99dffcb4e230|i27',
    'trunc|f4022b68230688d1c|i9',
    'trunc|fc033f3391bdde33a|i-19',
    'trunc|f403623169610edc0|i22',
    'trunc|fc00af10746d57a60|i-3',
    'trunc|fc11a35e9213db5c2|i-429434',
    'trunc|f410ee8635b915768|i253196',
    'trunc|fc124bb3c7bbc2c4f|i-679326',
    'trunc|fc11ab33f9ddd8402|i-437455',
    'trunc|f411fbddd767195e0|i520055',
    'trunc|f4105183d9c394940|i172807',
    'trunc|fc0ed2c9334797710|i-59748',
    'trunc|fc10c4301d961b0e4|i-231520',
    'trunc|fc11f598d4fe5b9e4|i-513635',
    'trunc|fc12b523519485963|i-895258',
    'trunc|fc1214e5e1049e434|i-567087',
    'trunc|f4100e3ffe5fb8c30|i138367',
    'trunc|fc12178424d2d2377|i-572449',
    'trunc|f410587cc42684298|i176377',
    'trunc|fc12511aa8ad11948|i-690389',
    'trunc|f4111dba9fae904a4|i292586',
    'trunc|f411181a369989954|i286824',
    'trunc|fc118299b320111b8|i-395878',
    'trunc|f410115d284f46718|i139962',
    'trunc|fc128e1c490bceba5|i-815330',
    'trunc|f4121cbeee2ae12b6|i583159',
    'trunc|fc12b50ccb7560b54|i-895078',
    'trunc|f41269a3f8d1f0982|i740639',
    'trunc|fc1238d190f353fcc|i-640652',
    'trunc|f40fd829350c2f150|i120873',
    'trunc|f6f5caaba4504d3b1|i27164238447557424056184364916265622959139' +
    '638859669547016853845855288141390862908587677090060118190915382138' +
    '730398884835118145998604606168419994272803247792851364773894110229' +
    '83681557049287969201513083092519206947626467095677501440',
    'trunc|f2137e68df362298c|i0',
    'trunc|f51ccdf1594e7c4e5|i11217523090598153530124843459904059384748' +
    '9419718431320255991596888943299411410820268032',
    'trunc|f7c087856e8d7ede3|i29808571976588636762042183745863431945977' +
    '423628897153677935245794385982747800918022495408345400180634825325' +
    '127341997992623212924205633780352692666921232115235414081551300338' +
    '376959855292052399311579750324263549400001298467338755933776210628' +
    '628178614185822802939108336325169345227070061412352',
    'trunc|f8940c80a0b71c57d|i0',
    'trunc|f60c58d082a7ec956|i14794260807493021208378289604119706446631' +
    '820391712717195280906979425915779598945741364262925480080126851938' +
    '0791913043825723208214665158837701863339400175288320',
    'trunc|f1ca62d8ab11fba38|i0',
    'trunc|f290818b35f23b02e|i0',
    'trunc|fbca20c357f98f142|i0',
    'trunc|f330349e814972c34|i0',
    'trunc|f03c1f3dd29de362a|i0',
    'trunc|f7d54de439c0999f8|i53311530171741325862468009541871174691211' +
    '990118972705336189661879141454873206555767717090439859789089936010' +
    '224956304460589105502014883219770965211028262439266353412483721615' +
    '723428905076190864614067192124234909040135564527995951516914274994' +
    '694547196407332986762511684545946441061689824888320163840',
    'trunc|ff75261b9e16b9e7b|i-5927108195977687984938857438029375754580' +
    '887119536836113472169175437684429380858479998728044286096956240828' +
    '138112106044270747888749005634242322007825168682334837840049012466' +
    '524478644341980048260514003034604556157845411479040509858308404854' +
    '92836576039896773098358177792',
    'trunc|f0092ade59f039114|i0',
    'trunc|f1090ff434eb0b03e|i0',
    'trunc|fd0e49f3cba660a59|i-4890351257540146720296691568877743182209' +
    '999537918425873645720221520550776346247168',
    'trunc|fd5d055c78b266080|i-2341529643545196679252004630830269477239' +
    '118843372989284876545831128197741211727059093823185804817663524864',
    'trunc|f78299aff6f0b4851|i67636122716504097054186197308250076304658' +
    '347037567018651166973877602452231944580884889395284163476940100704' +
    '656107520204170459531590541728464559039613490005149275656321294593' +
    '634233437163112438050993058724220441055264658167779554057220245642' +
    '22677010412067212808841678815232',
    'trunc|f3bd16befc87be13e|i0',
    'trunc|f290e97ccb597127b|i0',
    'trunc|f5ea81dc7910483cc|i96364936903051199029620363595902619105125' +
    '426401674644990329272244436035395988488704181594420411809300349060' +
    '45830824126225246769343646935242273456128',
    'trunc|f343339058b46716c|i0',
    'trunc|f2461ef5535edc9fe|i0',
    'trunc|f6b7cb4c7bd3ca48f|i58983738292117926951304780852696364933139' +
    '222828776059030446382131426219488242710132332026717886143904511406' +
    '293934022984845765697215057369039205158407144451847650936364244278' +
    '2491580905144120906461565839587934208',
    'trunc|fa5c009093536bcb8|i0',
    'atan2|f0000000000000000 f0000000000000000|f0000000000000000',
    'atan2|f0000000000000000 f8000000000000000|f400921fb54442d18',
    'atan2|f0000000000000000 f3ff0000000000000|f0000000000000000',
    'atan2|f0000000000000000 fbff0000000000000|f400921fb54442d18',
    'atan2|f0000000000000000 f4004000000000000|f0000000000000000',
    'atan2|f0000000000000000 fc008000000000000|f400921fb54442d18',
    'atan2|f0000000000000000 f3fe0000000000000|f0000000000000000',
    'atan2|f0000000000000000 f7ff0000000000000|f0000000000000000',
    'atan2|f0000000000000000 ffff0000000000000|f400921fb54442d18',
    'atan2|f0000000000000000 nan|nan',
    'atan2|f0000000000000000 f0000000000000001|f0000000000000000',
    'atan2|f0000000000000000 fffefffffffffffff|f400921fb54442d18',
    'atan2|f8000000000000000 f0000000000000000|f8000000000000000',
    'atan2|f8000000000000000 f8000000000000000|fc00921fb54442d18',
    'atan2|f8000000000000000 f3ff0000000000000|f8000000000000000',
    'atan2|f8000000000000000 fbff0000000000000|fc00921fb54442d18',
    'atan2|f8000000000000000 f4004000000000000|f8000000000000000',
    'atan2|f8000000000000000 fc008000000000000|fc00921fb54442d18',
    'atan2|f8000000000000000 f3fe0000000000000|f8000000000000000',
    'atan2|f8000000000000000 f7ff0000000000000|f8000000000000000',
    'atan2|f8000000000000000 ffff0000000000000|fc00921fb54442d18',
    'atan2|f8000000000000000 nan|nan',
    'atan2|f8000000000000000 f0000000000000001|f8000000000000000',
    'atan2|f8000000000000000 fffefffffffffffff|fc00921fb54442d18',
    'atan2|f3ff0000000000000 f0000000000000000|f3ff921fb54442d18',
    'atan2|f3ff0000000000000 f8000000000000000|f3ff921fb54442d18',
    'atan2|f3ff0000000000000 f3ff0000000000000|f3fe921fb54442d18',
    'atan2|f3ff0000000000000 fbff0000000000000|f4002d97c7f3321d2',
    'atan2|f3ff0000000000000 f4004000000000000|f3fd85a376b677dc0',
    'atan2|f3ff0000000000000 fc008000000000000|f40068f095fdf593c',
    'atan2|f3ff0000000000000 f3fe0000000000000|f3ff1b6e192ebbe44',
    'atan2|f3ff0000000000000 f7ff0000000000000|f0000000000000000',
    'atan2|f3ff0000000000000 ffff0000000000000|f400921fb54442d18',
    'atan2|f3ff0000000000000 nan|nan',
    'atan2|f3ff0000000000000 f0000000000000001|f3ff921fb54442d18',
    'atan2|f3ff0000000000000 fffefffffffffffff|f400921fb54442d18',
    'atan2|fbff0000000000000 f0000000000000000|fbff921fb54442d18',
    'atan2|fbff0000000000000 f8000000000000000|fbff921fb54442d18',
    'atan2|fbff0000000000000 f3ff0000000000000|fbfe921fb54442d18',
    'atan2|fbff0000000000000 fbff0000000000000|fc002d97c7f3321d2',
    'atan2|fbff0000000000000 f4004000000000000|fbfd85a376b677dc0',
    'atan2|fbff0000000000000 fc008000000000000|fc0068f095fdf593c',
    'atan2|fbff0000000000000 f3fe0000000000000|fbff1b6e192ebbe44',
    'atan2|fbff0000000000000 f7ff0000000000000|f8000000000000000',
    'atan2|fbff0000000000000 ffff0000000000000|fc00921fb54442d18',
    'atan2|fbff0000000000000 nan|nan',
    'atan2|fbff0000000000000 f0000000000000001|fbff921fb54442d18',
    'atan2|fbff0000000000000 fffefffffffffffff|fc00921fb54442d18',
    'atan2|f4004000000000000 f0000000000000000|f3ff921fb54442d18',
    'atan2|f4004000000000000 f8000000000000000|f3ff921fb54442d18',
    'atan2|f4004000000000000 f3ff0000000000000|f3ff30b6d796a4da8',
    'atan2|f4004000000000000 fbff0000000000000|f3fff38892f1e0c88',
    'atan2|f4004000000000000 f4004000000000000|f3fe921fb54442d18',
    'atan2|f4004000000000000 fc008000000000000|f400393286347d276',
    'atan2|f4004000000000000 f3fe0000000000000|f3ff5f97315254857',
    'atan2|f4004000000000000 f7ff0000000000000|f0000000000000000',
    'atan2|f4004000000000000 ffff0000000000000|f400921fb54442d18',
    'atan2|f4004000000000000 nan|nan',
    'atan2|f4004000000000000 f0000000000000001|f3ff921fb54442d18',
    'atan2|f4004000000000000 fffefffffffffffff|f400921fb54442d18',
    'atan2|fc008000000000000 f0000000000000000|fbff921fb54442d18',
    'atan2|fc008000000000000 f8000000000000000|fbff921fb54442d18',
    'atan2|fc008000000000000 f3ff0000000000000|fbff3fc176b7a8560',
    'atan2|fc008000000000000 fbff0000000000000|fbffe47df3d0dd4d1',
    'atan2|fc008000000000000 f4004000000000000|fbfec08aae496efa6',
    'atan2|fc008000000000000 fc008000000000000|fc002d97c7f3321d2',
    'atan2|fc008000000000000 f3fe0000000000000|fbff67d8863bc99bd',
    'atan2|fc008000000000000 f7ff0000000000000|f8000000000000000',
    'atan2|fc008000000000000 ffff0000000000000|fc00921fb54442d18',
    'atan2|fc008000000000000 nan|nan',
    'atan2|fc008000000000000 f0000000000000001|fbff921fb54442d18',
    'atan2|fc008000000000000 fffefffffffffffff|fc00921fb54442d18',
    'atan2|f3fe0000000000000 f0000000000000000|f3ff921fb54442d18',
    'atan2|f3fe0000000000000 f8000000000000000|f3ff921fb54442d18',
    'atan2|f3fe0000000000000 f3ff0000000000000|f3fddac670561bb4f',
    'atan2|f3fe0000000000000 fbff0000000000000|f40056c6e7397f5ae',
    'atan2|f3fe0000000000000 f4004000000000000|f3fc94441f8f7260b',
    'atan2|f3fe0000000000000 fc008000000000000|f4007cfc1dc00636a',
    'atan2|f3fe0000000000000 f3fe0000000000000|f3fe921fb54442d18',
    'atan2|f3fe0000000000000 f7ff0000000000000|f0000000000000000',
    'atan2|f3fe0000000000000 ffff0000000000000|f400921fb54442d18',
    'atan2|f3fe0000000000000 nan|nan',
    'atan2|f3fe0000000000000 f0000000000000001|f3ff921fb54442d18',
    'atan2|f3fe0000000000000 fffefffffffffffff|f400921fb54442d18',
    'atan2|f7ff0000000000000 f0000000000000000|f3ff921fb54442d18',
    'atan2|f7ff0000000000000 f8000000000000000|f3ff921fb54442d18',
    'atan2|f7ff0000000000000 f3ff0000000000000|f3ff921fb54442d18',
    'atan2|f7ff0000000000000 fbff0000000000000|f3ff921fb54442d18',
    'atan2|f7ff0000000000000 f4004000000000000|f3ff921fb54442d18',
    'atan2|f7ff0000000000000 fc008000000000000|f3ff921fb54442d18',
    'atan2|f7ff0000000000000 f3fe0000000000000|f3ff921fb54442d18',
    'atan2|f7ff0000000000000 f7ff0000000000000|f3fe921fb54442d18',
    'atan2|f7ff0000000000000 ffff0000000000000|f4002d97c7f3321d2',
    'atan2|f7ff0000000000000 nan|nan',
    'atan2|f7ff0000000000000 f0000000000000001|f3ff921fb54442d18',
    'atan2|f7ff0000000000000 fffefffffffffffff|f3ff921fb54442d18',
    'atan2|ffff0000000000000 f0000000000000000|fbff921fb54442d18',
    'atan2|ffff0000000000000 f8000000000000000|fbff921fb54442d18',
    'atan2|ffff0000000000000 f3ff0000000000000|fbff921fb54442d18',
    'atan2|ffff0000000000000 fbff0000000000000|fbff921fb54442d18',
    'atan2|ffff0000000000000 f4004000000000000|fbff921fb54442d18',
    'atan2|ffff0000000000000 fc008000000000000|fbff921fb54442d18',
    'atan2|ffff0000000000000 f3fe0000000000000|fbff921fb54442d18',
    'atan2|ffff0000000000000 f7ff0000000000000|fbfe921fb54442d18',
    'atan2|ffff0000000000000 ffff0000000000000|fc002d97c7f3321d2',
    'atan2|ffff0000000000000 nan|nan',
    'atan2|ffff0000000000000 f0000000000000001|fbff921fb54442d18',
    'atan2|ffff0000000000000 fffefffffffffffff|fbff921fb54442d18',
    'atan2|nan f0000000000000000|nan',
    'atan2|nan f8000000000000000|nan',
    'atan2|nan f3ff0000000000000|nan',
    'atan2|nan fbff0000000000000|nan',
    'atan2|nan f4004000000000000|nan',
    'atan2|nan fc008000000000000|nan',
    'atan2|nan f3fe0000000000000|nan',
    'atan2|nan f7ff0000000000000|nan',
    'atan2|nan ffff0000000000000|nan',
    'atan2|nan nan|nan',
    'atan2|nan f0000000000000001|nan',
    'atan2|nan fffefffffffffffff|nan',
    'atan2|f0000000000000001 f0000000000000000|f3ff921fb54442d18',
    'atan2|f0000000000000001 f8000000000000000|f3ff921fb54442d18',
    'atan2|f0000000000000001 f3ff0000000000000|f0000000000000001',
    'atan2|f0000000000000001 fbff0000000000000|f400921fb54442d18',
    'atan2|f0000000000000001 f4004000000000000|f0000000000000000',
    'atan2|f0000000000000001 fc008000000000000|f400921fb54442d18',
    'atan2|f0000000000000001 f3fe0000000000000|f0000000000000002',
    'atan2|f0000000000000001 f7ff0000000000000|f0000000000000000',
    'atan2|f0000000000000001 ffff0000000000000|f400921fb54442d18',
    'atan2|f0000000000000001 nan|nan',
    'atan2|f0000000000000001 f0000000000000001|f3fe921fb54442d18',
    'atan2|f0000000000000001 fffefffffffffffff|f400921fb54442d18',
    'atan2|fffefffffffffffff f0000000000000000|fbff921fb54442d18',
    'atan2|fffefffffffffffff f8000000000000000|fbff921fb54442d18',
    'atan2|fffefffffffffffff f3ff0000000000000|fbff921fb54442d18',
    'atan2|fffefffffffffffff fbff0000000000000|fbff921fb54442d18',
    'atan2|fffefffffffffffff f4004000000000000|fbff921fb54442d18',
    'atan2|fffefffffffffffff fc008000000000000|fbff921fb54442d18',
    'atan2|fffefffffffffffff f3fe0000000000000|fbff921fb54442d18',
    'atan2|fffefffffffffffff f7ff0000000000000|f8000000000000000',
    'atan2|fffefffffffffffff ffff0000000000000|fc00921fb54442d18',
    'atan2|fffefffffffffffff nan|nan',
    'atan2|fffefffffffffffff f0000000000000001|fbff921fb54442d18',
    'atan2|fffefffffffffffff fffefffffffffffff|fc002d97c7f3321d2',
    'atan2|f403061a5e35b0308 f4128894d9e331e1a|f3ef55d4e238868b5',
    'atan2|f412c20a48a8ee9ce fbd1578758973cdf9|f3ff921fb54442d18',
    'atan2|f412c1a07aed11e1e f4042382a168a9954|f3ff921d1d5e4b53e',
    'atan2|f3f087a2c73eb94b0 fc01a489f7cc5ff60|f400921f79aa4fc81',
    'atan2|fc02292596243cb1c f3baf835b8f5c7782|fbff921fb54442d18',
    'atan2|f40341a5b8bc5f00e f3e3c07a6a197f273|f3ff921fb542dddfa',
    'atan2|f4028b0c0609a0f80 fc042c69809ebe022|f4006977d0c0ca89a',
    'atan2|f3c88faae49a3dd41 ff42a973b19c4fe1d|f400921fb54442d18',
    'atan2|fbe7cba7747d6fd6a f411adebb5ef3b184|fbd511b47a8271db9',
    'atan2|f40305e1ceae65b5c fbd69b4052db44e62|f3ff921fb54442de1',
    'atan2|f4fd57b9a2d99b553 f403ee4f2101ff090|f3ff921fb54442d18',
    'atan2|f3d04c4978486a3ad fc03b6d24a3e18fc2|f400921fb54442d18',
    'atan2|f9767734b777b328e f356af43f38296901|fa1ebd7228982ac53',
    'atan2|fc0cfdb40c6e20640 fc123a7a7490e4a67|fc008ee20a7e45fc1',
    'atan2|fbf7141cb90b6cc5a f776996aad14b6a63|f87f594b75eac6a93',
    'atan2|f3ea7996076f4135f f15c64a4c4e802d60|f3ff921fb54442d18',
    'atan2|f40325d56724c65c8 fc0d959eb9a8ddb00|f400920886eee000f',
    'atan2|f4117499b35c3ae50 fc0428d8c3d7e75fe|f3ff922614e2e35de',
    'atan2|fc12e2422525a3e0c febe6b52df5c85306|fc00921fb54442d18',
    'atan2|f7b2a97bcf00d2a39 f4023b7b4ac72f084|f3ff921fb54442d18',
    'atan2|f4df8129288673725 f8a26da5f24d6f350|f3ff921fb54442d18',
    'atan2|f453ec8acf066f651 f40409eb10c6f1e3e|f3ff921fb54442d18',
    'atan2|f4091eb9cf9920a00 fc026bf00db8a4690|f3ff94a98ff570c95',
    'atan2|fbdfe13d7934a6ec7 f3cb8319550774271|fbff921fa86587659',
    'atan2|f4029e710211c5b88 f40348fa0f65aab08|f3fe1fcd0dc0e8da0',
    'atan2|f403e44db5cd00b60 fbe5fe39592feabba|f3ff921fb548799fc',
    'atan2|f3d1fc98b4156bf56 fc12c29008d664750|f400921fb54442d18',
    'atan2|fc122b2c8268bec0e fbfe3d9945c1a7f80|fbff921fc64084306',
    'atan2|f449d7e738e04e49c fc039ccda1df88588|f3ff921fb54442d18',
    'atan2|f3e422a3c1c96e767 f4032f141ec290d84|f3dfeafc8ea8193fa',
    'atan2|fbda331f570a650f2 fc04346fd23f6aaa0|fc00921fb54442b1a',
    'atan2|fc11395e8215745bc f3c6a30d0cf9d7be9|fbff921fb54442d18',
    'atan2|fc038931bd99cdff1 f403c857701d61414|fbfe6c22d1208450a',
    'atan2|f40392b09ca0ecdd4 fc0021460fac2b880|f3ffa90cb82f4aa87',
    'atan2|f3af0c6325b0ab4f3 fc042a132838cc6e8|f400921fb54442d18',
    'atan2|fc03091f6e6d4ddbc f3a328fee08db9b70|fbff921fb54442d18',
    'atan2|fc01dcddae735e230 f3d3680653989a689|fbff921fb54442ce8',
    'atan2|fe7c11ff44e391c8d fc02f608fbcfb4ea8|fbff921fb54442d18',
    'atan2|f3dfcc4496f8e8eb5 f49f1dd1efd5ad535|f33f9c3f5810dedd5',
    'atan2|fc038747d8a2f2530 fba6a834c2de43f1b|fbff921fb54442d18',
    'atan2|f400395f522a58300 f3e12c99c1b8c7ba4|f3ff921fb54257af7',
    'atan2|f8c4623b2181417a1 fc0422ce54d126fd8|fc00921fb54442d18',
    'atan2|fc03d40c0d5c516cb fc02acaf608a14a8a|fc000007f1ae2867d',
    'atan2|f40431f03ec7f7e90 fbffba805e72029c0|f3ff9dafde0ad42ae',
    'atan2|fc0f16efbd4b48f78 f3cc0bb2e7aa07692|fbff921fb54442d18',
    'atan2|fc0416b39bf8620cb fd280b990f7e288be|fc00921fb54442d18',
    'atan2|f50d7fbd57a9f5b37 fc0210547bc70bf92|f3ff921fb54442d18',
    'atan2|f412d22a1138419aa f8000000000005962|f3ff921fb54442d18',
    'atan2|f402c51a71ac2d878 f40ed3b0c830b5ac0|f3f2f007dd6e39fa4',
    'atan2|f403e2fdfd6e4c12c fbf1b5ef5d38843d7|f3ff921fef4bd6aa8',
    'atan2|f3ffcb017cda98fc0 f3d51e0baefb5763d|f3ff921fb54442a9a',
    'atan2|f403f74c331996e2c fc03a511bea6e3a4f|f400223c82cbccb5e',
    'atan2|f40121d3bd525a740 fc0370c57e8ee4f8e|f400794a625d7f881',
    'atan2|f402e76c2f4ff418c fc12b83fbfd03569c|f400921f278d1a711',
    'atan2|fc036fc0b4b94d45c f403d9fd9f5231c38|fbfe51d7e27e78fe5',
    'atan2|f410bff16bfd4aac0 f403342cb9948d9f8|f3ff921a3449f4c6a',
    'atan2|fc03c93be892b16e4 fa2d0954117398dd8|fbff921fb54442d18',
    'atan2|fc12836372269fcea fc03c571f9a738773|fbff92220c9269bb8',
    'atan2|f411ad08a68e5a584 fc12a8dc65fd8a79e|f40056466bd19345f',
    'atan2|f40053e049fd6cbc0 fc122e3ed7dcff165|f400921f914853dd4',
    'pow|f0000000000000000 f0000000000000000|f3ff0000000000000',
    'pow|f0000000000000000 f8000000000000000|f3ff0000000000000',
    'pow|f0000000000000000 f3ff0000000000000|f0000000000000000',
    'pow|f0000000000000000 fbff0000000000000|!ValueError:math domain er' +
    'ror',
    'pow|f0000000000000000 f4004000000000000|f0000000000000000',
    'pow|f0000000000000000 fc008000000000000|!ValueError:math domain er' +
    'ror',
    'pow|f0000000000000000 f3fe0000000000000|f0000000000000000',
    'pow|f0000000000000000 f7ff0000000000000|f0000000000000000',
    'pow|f0000000000000000 ffff0000000000000|f7ff0000000000000',
    'pow|f0000000000000000 nan|nan',
    'pow|f0000000000000000 f0000000000000001|f0000000000000000',
    'pow|f0000000000000000 fffefffffffffffff|!ValueError:math domain er' +
    'ror',
    'pow|f8000000000000000 f0000000000000000|f3ff0000000000000',
    'pow|f8000000000000000 f8000000000000000|f3ff0000000000000',
    'pow|f8000000000000000 f3ff0000000000000|f8000000000000000',
    'pow|f8000000000000000 fbff0000000000000|!ValueError:math domain er' +
    'ror',
    'pow|f8000000000000000 f4004000000000000|f0000000000000000',
    'pow|f8000000000000000 fc008000000000000|!ValueError:math domain er' +
    'ror',
    'pow|f8000000000000000 f3fe0000000000000|f0000000000000000',
    'pow|f8000000000000000 f7ff0000000000000|f0000000000000000',
    'pow|f8000000000000000 ffff0000000000000|f7ff0000000000000',
    'pow|f8000000000000000 nan|nan',
    'pow|f8000000000000000 f0000000000000001|f0000000000000000',
    'pow|f8000000000000000 fffefffffffffffff|!ValueError:math domain er' +
    'ror',
    'pow|f3ff0000000000000 f0000000000000000|f3ff0000000000000',
    'pow|f3ff0000000000000 f8000000000000000|f3ff0000000000000',
    'pow|f3ff0000000000000 f3ff0000000000000|f3ff0000000000000',
    'pow|f3ff0000000000000 fbff0000000000000|f3ff0000000000000',
    'pow|f3ff0000000000000 f4004000000000000|f3ff0000000000000',
    'pow|f3ff0000000000000 fc008000000000000|f3ff0000000000000',
    'pow|f3ff0000000000000 f3fe0000000000000|f3ff0000000000000',
    'pow|f3ff0000000000000 f7ff0000000000000|f3ff0000000000000',
    'pow|f3ff0000000000000 ffff0000000000000|f3ff0000000000000',
    'pow|f3ff0000000000000 nan|f3ff0000000000000',
    'pow|f3ff0000000000000 f0000000000000001|f3ff0000000000000',
    'pow|f3ff0000000000000 fffefffffffffffff|f3ff0000000000000',
    'pow|fbff0000000000000 f0000000000000000|f3ff0000000000000',
    'pow|fbff0000000000000 f8000000000000000|f3ff0000000000000',
    'pow|fbff0000000000000 f3ff0000000000000|fbff0000000000000',
    'pow|fbff0000000000000 fbff0000000000000|fbff0000000000000',
    'pow|fbff0000000000000 f4004000000000000|!ValueError:math domain er' +
    'ror',
    'pow|fbff0000000000000 fc008000000000000|fbff0000000000000',
    'pow|fbff0000000000000 f3fe0000000000000|!ValueError:math domain er' +
    'ror',
    'pow|fbff0000000000000 f7ff0000000000000|f3ff0000000000000',
    'pow|fbff0000000000000 ffff0000000000000|f3ff0000000000000',
    'pow|fbff0000000000000 nan|nan',
    'pow|fbff0000000000000 f0000000000000001|!ValueError:math domain er' +
    'ror',
    'pow|fbff0000000000000 fffefffffffffffff|f3ff0000000000000',
    'pow|f4004000000000000 f0000000000000000|f3ff0000000000000',
    'pow|f4004000000000000 f8000000000000000|f3ff0000000000000',
    'pow|f4004000000000000 f3ff0000000000000|f4004000000000000',
    'pow|f4004000000000000 fbff0000000000000|f3fd999999999999a',
    'pow|f4004000000000000 f4004000000000000|f4023c3a4edfa9759',
    'pow|f4004000000000000 fc008000000000000|f3fb0624dd2f1a9fc',
    'pow|f4004000000000000 f3fe0000000000000|f3ff94c583ada5b53',
    'pow|f4004000000000000 f7ff0000000000000|f7ff0000000000000',
    'pow|f4004000000000000 ffff0000000000000|f0000000000000000',
    'pow|f4004000000000000 nan|nan',
    'pow|f4004000000000000 f0000000000000001|f3ff0000000000000',
    'pow|f4004000000000000 fffefffffffffffff|f0000000000000000',
    'pow|fc008000000000000 f0000000000000000|f3ff0000000000000',
    'pow|fc008000000000000 f8000000000000000|f3ff0000000000000',
    'pow|fc008000000000000 f3ff0000000000000|fc008000000000000',
    'pow|fc008000000000000 fbff0000000000000|fbfd5555555555555',
    'pow|fc008000000000000 f4004000000000000|!ValueError:math domain er' +
    'ror',
    'pow|fc008000000000000 fc008000000000000|fbfa2f684bda12f68',
    'pow|fc008000000000000 f3fe0000000000000|!ValueError:math domain er' +
    'ror',
    'pow|fc008000000000000 f7ff0000000000000|f7ff0000000000000',
    'pow|fc008000000000000 ffff0000000000000|f0000000000000000',
    'pow|fc008000000000000 nan|nan',
    'pow|fc008000000000000 f0000000000000001|!ValueError:math domain er' +
    'ror',
    'pow|fc008000000000000 fffefffffffffffff|f0000000000000000',
    'pow|f3fe0000000000000 f0000000000000000|f3ff0000000000000',
    'pow|f3fe0000000000000 f8000000000000000|f3ff0000000000000',
    'pow|f3fe0000000000000 f3ff0000000000000|f3fe0000000000000',
    'pow|f3fe0000000000000 fbff0000000000000|f4000000000000000',
    'pow|f3fe0000000000000 f4004000000000000|f3fc6a09e667f3bcd',
    'pow|f3fe0000000000000 fc008000000000000|f4020000000000000',
    'pow|f3fe0000000000000 f3fe0000000000000|f3fe6a09e667f3bcd',
    'pow|f3fe0000000000000 f7ff0000000000000|f0000000000000000',
    'pow|f3fe0000000000000 ffff0000000000000|f7ff0000000000000',
    'pow|f3fe0000000000000 nan|nan',
    'pow|f3fe0000000000000 f0000000000000001|f3ff0000000000000',
    'pow|f3fe0000000000000 fffefffffffffffff|!OverflowError:math range ' +
    'error',
    'pow|f7ff0000000000000 f0000000000000000|f3ff0000000000000',
    'pow|f7ff0000000000000 f8000000000000000|f3ff0000000000000',
    'pow|f7ff0000000000000 f3ff0000000000000|f7ff0000000000000',
    'pow|f7ff0000000000000 fbff0000000000000|f0000000000000000',
    'pow|f7ff0000000000000 f4004000000000000|f7ff0000000000000',
    'pow|f7ff0000000000000 fc008000000000000|f0000000000000000',
    'pow|f7ff0000000000000 f3fe0000000000000|f7ff0000000000000',
    'pow|f7ff0000000000000 f7ff0000000000000|f7ff0000000000000',
    'pow|f7ff0000000000000 ffff0000000000000|f0000000000000000',
    'pow|f7ff0000000000000 nan|nan',
    'pow|f7ff0000000000000 f0000000000000001|f7ff0000000000000',
    'pow|f7ff0000000000000 fffefffffffffffff|f0000000000000000',
    'pow|ffff0000000000000 f0000000000000000|f3ff0000000000000',
    'pow|ffff0000000000000 f8000000000000000|f3ff0000000000000',
    'pow|ffff0000000000000 f3ff0000000000000|ffff0000000000000',
    'pow|ffff0000000000000 fbff0000000000000|f8000000000000000',
    'pow|ffff0000000000000 f4004000000000000|f7ff0000000000000',
    'pow|ffff0000000000000 fc008000000000000|f8000000000000000',
    'pow|ffff0000000000000 f3fe0000000000000|f7ff0000000000000',
    'pow|ffff0000000000000 f7ff0000000000000|f7ff0000000000000',
    'pow|ffff0000000000000 ffff0000000000000|f0000000000000000',
    'pow|ffff0000000000000 nan|nan',
    'pow|ffff0000000000000 f0000000000000001|f7ff0000000000000',
    'pow|ffff0000000000000 fffefffffffffffff|f0000000000000000',
    'pow|nan f0000000000000000|f3ff0000000000000',
    'pow|nan f8000000000000000|f3ff0000000000000',
    'pow|nan f3ff0000000000000|nan',
    'pow|nan fbff0000000000000|nan',
    'pow|nan f4004000000000000|nan',
    'pow|nan fc008000000000000|nan',
    'pow|nan f3fe0000000000000|nan',
    'pow|nan f7ff0000000000000|nan',
    'pow|nan ffff0000000000000|nan',
    'pow|nan nan|nan',
    'pow|nan f0000000000000001|nan',
    'pow|nan fffefffffffffffff|nan',
    'pow|f0000000000000001 f0000000000000000|f3ff0000000000000',
    'pow|f0000000000000001 f8000000000000000|f3ff0000000000000',
    'pow|f0000000000000001 f3ff0000000000000|f0000000000000001',
    'pow|f0000000000000001 fbff0000000000000|!OverflowError:math range ' +
    'error',
    'pow|f0000000000000001 f4004000000000000|f0000000000000000',
    'pow|f0000000000000001 fc008000000000000|!OverflowError:math range ' +
    'error',
    'pow|f0000000000000001 f3fe0000000000000|f1e60000000000000',
    'pow|f0000000000000001 f7ff0000000000000|f0000000000000000',
    'pow|f0000000000000001 ffff0000000000000|f7ff0000000000000',
    'pow|f0000000000000001 nan|nan',
    'pow|f0000000000000001 f0000000000000001|f3ff0000000000000',
    'pow|f0000000000000001 fffefffffffffffff|!OverflowError:math range ' +
    'error',
    'pow|fffefffffffffffff f0000000000000000|f3ff0000000000000',
    'pow|fffefffffffffffff f8000000000000000|f3ff0000000000000',
    'pow|fffefffffffffffff f3ff0000000000000|fffefffffffffffff',
    'pow|fffefffffffffffff fbff0000000000000|f8004000000000000',
    'pow|fffefffffffffffff f4004000000000000|!ValueError:math domain er' +
    'ror',
    'pow|fffefffffffffffff fc008000000000000|f8000000000000000',
    'pow|fffefffffffffffff f3fe0000000000000|!ValueError:math domain er' +
    'ror',
    'pow|fffefffffffffffff f7ff0000000000000|f7ff0000000000000',
    'pow|fffefffffffffffff ffff0000000000000|f0000000000000000',
    'pow|fffefffffffffffff nan|nan',
    'pow|fffefffffffffffff f0000000000000001|!ValueError:math domain er' +
    'ror',
    'pow|fffefffffffffffff fffefffffffffffff|f0000000000000000',
    'pow|fc01c2b0b193f8600 f403f206de99b35c0|!ValueError:math domain er' +
    'ror',
    'pow|f40fe6fd98ac67320 f403c9fc8b472f0c4|f5e374e1225ca3f75',
    'pow|f3be12dbca4308444 fc12c4b84599d310d|!OverflowError:math range ' +
    'error',
    'pow|fc03bae758258e631 f01b066c2a95eb51d|!ValueError:math domain er' +
    'ror',
    'pow|fc03d8693e29e47b6 fbffda91761df0a00|!ValueError:math domain er' +
    'ror',
    'pow|f403b3b429e32048c fb9c1d450846b6add|f3ff0000000000000',
    'pow|f3a1f9f77a2077216 f403bbd28fc9c6324|f0000000000000000',
    'pow|f40412572559bbffa f40ff43470d4ea870|!OverflowError:math range ' +
    'error',
    'pow|f412161830ff80070 f403ec186afc1a328|f64b068eeb6d28795',
    'pow|f4113b27d818c3f20 fc024cd7758bd8870|f34093aa2b4c0001f',
    'pow|f3dc5a0cc37038389 fbbf0445051bf2bcf|f3ff0000000000000',
    'pow|fb9204767ba67ec16 f41218ef8d35f0978|!ValueError:math domain er' +
    'ror',
    'pow|fbdeb4b6262681e22 f4043d92745cd0504|!ValueError:math domain er' +
    'ror',
    'pow|f410f40e3f812be40 fc01504f6cebb15c0|f3a081cbd39564f62',
    'pow|f382184f3034cf0bc fc043c43712e0daaf|!OverflowError:math range ' +
    'error',
    'pow|f40362755bfc2d9d4 f3b7320fd8fbb877a|f3ff0000000000000',
    'pow|fbcc363c13c100f31 f40323bd142485fee|!ValueError:math domain er' +
    'ror',
    'pow|f402bd6f28f128ce8 fc03ed5d4be0b5100|f389ceef65f907bc5',
    'pow|f410dd1fe2014e998 f3bb0ef09639d5224|f3ff0000000000000',
    'pow|fc0389465249aa018 f3d6eca29590a0a45|!ValueError:math domain er' +
    'ror',
    'pow|fd9cd8486e2537c99 f3cf79f58b6033ef5|!ValueError:math domain er' +
    'ror',
    'pow|fbbcfa7e50e87380a fc043f5f929d5a746|!ValueError:math domain er' +
    'ror',
    'pow|fbfc3e22b2ede9d78 f41199a9d0e0e9784|!ValueError:math domain er' +
    'ror',
    'pow|f41240967feaf0136 f4031a1ddffb0f59c|f553aa8f187be4f99',
    'pow|f3ccb225945e5437f fbff8fc26bd368040|f44d5d9c93edf6ef5',
    'pow|fae60473d9bc5b132 fc01921ce31fbd588|!ValueError:math domain er' +
    'ror',
    'pow|f58800d717afa67aa fc10950a3fcf638a0|f0000000000000000',
    'pow|f403982f7104091a8 f4043690a9dd0eaba|f4b4549b0d83fb693',
    'pow|fbb47ef25ccddc521 fc043a77d3e55f83f|!ValueError:math domain er' +
    'ror',
    'pow|f3f8f1a50b723028d f403e6df17bad5744|f34720f7202281ed1',
    'pow|fc0408a2f4ff8d3e3 fbbc02c53b4f838fa|!ValueError:math domain er' +
    'ror',
    'pow|f907248fea61ea92f f412815e11590762a|!ValueError:math domain er' +
    'ror',
    'pow|fc12b44881bf5b264 f403cae613b597368|!ValueError:math domain er' +
    'ror',
    'pow|f80000000000af79a f88547f59dfd2b106|!ValueError:math domain er' +
    'ror',
    'pow|fc036756c6e9ef7be f40248b57417b70cc|!ValueError:math domain er' +
    'ror',
    'pow|f41247ecfd1830772 f40fce3e534e2d230|!OverflowError:math range ' +
    'error',
    'pow|fbf7bab3e94b5d448 f4009a86c18a346e0|!ValueError:math domain er' +
    'ror',
    'pow|f410ed69c7da6b3c8 f184dd7dc92edb086|f3ff0000000000000',
    'pow|f2a619ea0688e8078 fc02356a3fb53f594|!OverflowError:math range ' +
    'error',
    'pow|f40300f20e4f84678 f402b686725eb6c74|f435d9ee8704b9b05',
    'pow|fc042a34736d1f5a6 fc0f324b1be3bd9e8|!ValueError:math domain er' +
    'ror',
    'pow|fc0337b18454a4eb2 fc03751c0698debda|!ValueError:math domain er' +
    'ror',
    'pow|fc0245e9b94c92924 fbf836f7823815b11|!ValueError:math domain er' +
    'ror',
    'pow|fca80068223f7640c f1f184c7c8127c8a8|!ValueError:math domain er' +
    'ror',
    'pow|fc03ab670b5896220 fc113801d7b69a4fa|!ValueError:math domain er' +
    'ror',
    'pow|f39940c58f1aa4990 fc0dc732011de07e0|!OverflowError:math range ' +
    'error',
    'pow|f40faef4a4a696f30 fc0361f47d23371cf|f28c57177c0d68f37',
    'pow|fc03d68b7cb5770dc f41250f87e97a06d6|!ValueError:math domain er' +
    'ror',
    'pow|f3a0a68abf72efc3c f4020f2282844efa4|f0e024dd25f401a47',
    'pow|fb160a3e8e24dc985 f66f5a2c974cbdac8|f0000000000000000',
    'pow|f412125a36eb54214 f411c3b673a196800|!OverflowError:math range ' +
    'error',
    'pow|f40392cd43154fcb8 fc02a40ae390853fc|f3c1e16123dabb4e8',
    'pow|fc11128956ce13e2a fbe39230e58eee5cf|!ValueError:math domain er' +
    'ror',
    'pow|f3d757563089f6525 fc0013770de65be00|f454204f0822713f4',
    'pow|fb9a1031c4b188c32 f2de3d5d2bd21f36e|!ValueError:math domain er' +
    'ror',
    'pow|f3d1a4d7a8b211583 f4125d74872dde168|f0000000000000000',
    'pow|fff02edeea7b53ca2 f403d573d920692b4|!ValueError:math domain er' +
    'ror',
    'pow|fc010c4e5309265a0 f4033a71d3bc96700|!ValueError:math domain er' +
    'ror',
    'pow|fc0f6fa79077dcd40 f4108916748685f70|!ValueError:math domain er' +
    'ror',
    'pow|f70efa54ca317e39b f373ba8af1c520cb3|f3ff0000000000000',
    'copysign|f0000000000000000 f0000000000000000|f0000000000000000',
    'copysign|f0000000000000000 f8000000000000000|f8000000000000000',
    'copysign|f0000000000000000 f3ff0000000000000|f0000000000000000',
    'copysign|f0000000000000000 fbff0000000000000|f8000000000000000',
    'copysign|f0000000000000000 f4004000000000000|f0000000000000000',
    'copysign|f0000000000000000 fc008000000000000|f8000000000000000',
    'copysign|f0000000000000000 f3fe0000000000000|f0000000000000000',
    'copysign|f0000000000000000 f7ff0000000000000|f0000000000000000',
    'copysign|f0000000000000000 ffff0000000000000|f8000000000000000',
    'copysign|f0000000000000000 nan|f0000000000000000',
    'copysign|f0000000000000000 f0000000000000001|f0000000000000000',
    'copysign|f0000000000000000 fffefffffffffffff|f8000000000000000',
    'copysign|f8000000000000000 f0000000000000000|f0000000000000000',
    'copysign|f8000000000000000 f8000000000000000|f8000000000000000',
    'copysign|f8000000000000000 f3ff0000000000000|f0000000000000000',
    'copysign|f8000000000000000 fbff0000000000000|f8000000000000000',
    'copysign|f8000000000000000 f4004000000000000|f0000000000000000',
    'copysign|f8000000000000000 fc008000000000000|f8000000000000000',
    'copysign|f8000000000000000 f3fe0000000000000|f0000000000000000',
    'copysign|f8000000000000000 f7ff0000000000000|f0000000000000000',
    'copysign|f8000000000000000 ffff0000000000000|f8000000000000000',
    'copysign|f8000000000000000 nan|f0000000000000000',
    'copysign|f8000000000000000 f0000000000000001|f0000000000000000',
    'copysign|f8000000000000000 fffefffffffffffff|f8000000000000000',
    'copysign|f3ff0000000000000 f0000000000000000|f3ff0000000000000',
    'copysign|f3ff0000000000000 f8000000000000000|fbff0000000000000',
    'copysign|f3ff0000000000000 f3ff0000000000000|f3ff0000000000000',
    'copysign|f3ff0000000000000 fbff0000000000000|fbff0000000000000',
    'copysign|f3ff0000000000000 f4004000000000000|f3ff0000000000000',
    'copysign|f3ff0000000000000 fc008000000000000|fbff0000000000000',
    'copysign|f3ff0000000000000 f3fe0000000000000|f3ff0000000000000',
    'copysign|f3ff0000000000000 f7ff0000000000000|f3ff0000000000000',
    'copysign|f3ff0000000000000 ffff0000000000000|fbff0000000000000',
    'copysign|f3ff0000000000000 nan|f3ff0000000000000',
    'copysign|f3ff0000000000000 f0000000000000001|f3ff0000000000000',
    'copysign|f3ff0000000000000 fffefffffffffffff|fbff0000000000000',
    'copysign|fbff0000000000000 f0000000000000000|f3ff0000000000000',
    'copysign|fbff0000000000000 f8000000000000000|fbff0000000000000',
    'copysign|fbff0000000000000 f3ff0000000000000|f3ff0000000000000',
    'copysign|fbff0000000000000 fbff0000000000000|fbff0000000000000',
    'copysign|fbff0000000000000 f4004000000000000|f3ff0000000000000',
    'copysign|fbff0000000000000 fc008000000000000|fbff0000000000000',
    'copysign|fbff0000000000000 f3fe0000000000000|f3ff0000000000000',
    'copysign|fbff0000000000000 f7ff0000000000000|f3ff0000000000000',
    'copysign|fbff0000000000000 ffff0000000000000|fbff0000000000000',
    'copysign|fbff0000000000000 nan|f3ff0000000000000',
    'copysign|fbff0000000000000 f0000000000000001|f3ff0000000000000',
    'copysign|fbff0000000000000 fffefffffffffffff|fbff0000000000000',
    'copysign|f4004000000000000 f0000000000000000|f4004000000000000',
    'copysign|f4004000000000000 f8000000000000000|fc004000000000000',
    'copysign|f4004000000000000 f3ff0000000000000|f4004000000000000',
    'copysign|f4004000000000000 fbff0000000000000|fc004000000000000',
    'copysign|f4004000000000000 f4004000000000000|f4004000000000000',
    'copysign|f4004000000000000 fc008000000000000|fc004000000000000',
    'copysign|f4004000000000000 f3fe0000000000000|f4004000000000000',
    'copysign|f4004000000000000 f7ff0000000000000|f4004000000000000',
    'copysign|f4004000000000000 ffff0000000000000|fc004000000000000',
    'copysign|f4004000000000000 nan|f4004000000000000',
    'copysign|f4004000000000000 f0000000000000001|f4004000000000000',
    'copysign|f4004000000000000 fffefffffffffffff|fc004000000000000',
    'copysign|fc008000000000000 f0000000000000000|f4008000000000000',
    'copysign|fc008000000000000 f8000000000000000|fc008000000000000',
    'copysign|fc008000000000000 f3ff0000000000000|f4008000000000000',
    'copysign|fc008000000000000 fbff0000000000000|fc008000000000000',
    'copysign|fc008000000000000 f4004000000000000|f4008000000000000',
    'copysign|fc008000000000000 fc008000000000000|fc008000000000000',
    'copysign|fc008000000000000 f3fe0000000000000|f4008000000000000',
    'copysign|fc008000000000000 f7ff0000000000000|f4008000000000000',
    'copysign|fc008000000000000 ffff0000000000000|fc008000000000000',
    'copysign|fc008000000000000 nan|f4008000000000000',
    'copysign|fc008000000000000 f0000000000000001|f4008000000000000',
    'copysign|fc008000000000000 fffefffffffffffff|fc008000000000000',
    'copysign|f3fe0000000000000 f0000000000000000|f3fe0000000000000',
    'copysign|f3fe0000000000000 f8000000000000000|fbfe0000000000000',
    'copysign|f3fe0000000000000 f3ff0000000000000|f3fe0000000000000',
    'copysign|f3fe0000000000000 fbff0000000000000|fbfe0000000000000',
    'copysign|f3fe0000000000000 f4004000000000000|f3fe0000000000000',
    'copysign|f3fe0000000000000 fc008000000000000|fbfe0000000000000',
    'copysign|f3fe0000000000000 f3fe0000000000000|f3fe0000000000000',
    'copysign|f3fe0000000000000 f7ff0000000000000|f3fe0000000000000',
    'copysign|f3fe0000000000000 ffff0000000000000|fbfe0000000000000',
    'copysign|f3fe0000000000000 nan|f3fe0000000000000',
    'copysign|f3fe0000000000000 f0000000000000001|f3fe0000000000000',
    'copysign|f3fe0000000000000 fffefffffffffffff|fbfe0000000000000',
    'copysign|f7ff0000000000000 f0000000000000000|f7ff0000000000000',
    'copysign|f7ff0000000000000 f8000000000000000|ffff0000000000000',
    'copysign|f7ff0000000000000 f3ff0000000000000|f7ff0000000000000',
    'copysign|f7ff0000000000000 fbff0000000000000|ffff0000000000000',
    'copysign|f7ff0000000000000 f4004000000000000|f7ff0000000000000',
    'copysign|f7ff0000000000000 fc008000000000000|ffff0000000000000',
    'copysign|f7ff0000000000000 f3fe0000000000000|f7ff0000000000000',
    'copysign|f7ff0000000000000 f7ff0000000000000|f7ff0000000000000',
    'copysign|f7ff0000000000000 ffff0000000000000|ffff0000000000000',
    'copysign|f7ff0000000000000 nan|f7ff0000000000000',
    'copysign|f7ff0000000000000 f0000000000000001|f7ff0000000000000',
    'copysign|f7ff0000000000000 fffefffffffffffff|ffff0000000000000',
    'copysign|ffff0000000000000 f0000000000000000|f7ff0000000000000',
    'copysign|ffff0000000000000 f8000000000000000|ffff0000000000000',
    'copysign|ffff0000000000000 f3ff0000000000000|f7ff0000000000000',
    'copysign|ffff0000000000000 fbff0000000000000|ffff0000000000000',
    'copysign|ffff0000000000000 f4004000000000000|f7ff0000000000000',
    'copysign|ffff0000000000000 fc008000000000000|ffff0000000000000',
    'copysign|ffff0000000000000 f3fe0000000000000|f7ff0000000000000',
    'copysign|ffff0000000000000 f7ff0000000000000|f7ff0000000000000',
    'copysign|ffff0000000000000 ffff0000000000000|ffff0000000000000',
    'copysign|ffff0000000000000 nan|f7ff0000000000000',
    'copysign|ffff0000000000000 f0000000000000001|f7ff0000000000000',
    'copysign|ffff0000000000000 fffefffffffffffff|ffff0000000000000',
    'copysign|nan f0000000000000000|nan',
    'copysign|nan f8000000000000000|nan',
    'copysign|nan f3ff0000000000000|nan',
    'copysign|nan fbff0000000000000|nan',
    'copysign|nan f4004000000000000|nan',
    'copysign|nan fc008000000000000|nan',
    'copysign|nan f3fe0000000000000|nan',
    'copysign|nan f7ff0000000000000|nan',
    'copysign|nan ffff0000000000000|nan',
    'copysign|nan nan|nan',
    'copysign|nan f0000000000000001|nan',
    'copysign|nan fffefffffffffffff|nan',
    'copysign|f0000000000000001 f0000000000000000|f0000000000000001',
    'copysign|f0000000000000001 f8000000000000000|f8000000000000001',
    'copysign|f0000000000000001 f3ff0000000000000|f0000000000000001',
    'copysign|f0000000000000001 fbff0000000000000|f8000000000000001',
    'copysign|f0000000000000001 f4004000000000000|f0000000000000001',
    'copysign|f0000000000000001 fc008000000000000|f8000000000000001',
    'copysign|f0000000000000001 f3fe0000000000000|f0000000000000001',
    'copysign|f0000000000000001 f7ff0000000000000|f0000000000000001',
    'copysign|f0000000000000001 ffff0000000000000|f8000000000000001',
    'copysign|f0000000000000001 nan|f0000000000000001',
    'copysign|f0000000000000001 f0000000000000001|f0000000000000001',
    'copysign|f0000000000000001 fffefffffffffffff|f8000000000000001',
    'copysign|fffefffffffffffff f0000000000000000|f7fefffffffffffff',
    'copysign|fffefffffffffffff f8000000000000000|fffefffffffffffff',
    'copysign|fffefffffffffffff f3ff0000000000000|f7fefffffffffffff',
    'copysign|fffefffffffffffff fbff0000000000000|fffefffffffffffff',
    'copysign|fffefffffffffffff f4004000000000000|f7fefffffffffffff',
    'copysign|fffefffffffffffff fc008000000000000|fffefffffffffffff',
    'copysign|fffefffffffffffff f3fe0000000000000|f7fefffffffffffff',
    'copysign|fffefffffffffffff f7ff0000000000000|f7fefffffffffffff',
    'copysign|fffefffffffffffff ffff0000000000000|fffefffffffffffff',
    'copysign|fffefffffffffffff nan|f7fefffffffffffff',
    'copysign|fffefffffffffffff f0000000000000001|f7fefffffffffffff',
    'copysign|fffefffffffffffff fffefffffffffffff|fffefffffffffffff',
    'copysign|f411109350c354114 f41216104c8d13c20|f411109350c354114',
    'copysign|f3ed86598a79a4b22 f3f70900c7cf27066|f3ed86598a79a4b22',
    'copysign|f974e4bb1cf3b8347 fc041267cd86034a6|f974e4bb1cf3b8347',
    'copysign|fbbb446968df33298 ff951d996ebefff03|fbbb446968df33298',
    'copysign|f95e5c0dbf58c6a27 f38712b0bf5805af4|f15e5c0dbf58c6a27',
    'copysign|fc03f517ca3ae4596 f4117e1467789da34|f403f517ca3ae4596',
    'copysign|f402735a6ea9ab3a8 f87eaaf43dc433b5f|fc02735a6ea9ab3a8',
    'copysign|f4110babe44e1d898 f402a72b0330bbc80|f4110babe44e1d898',
    'copysign|f62036730c1f4f7be f402fb82e63bc1270|f62036730c1f4f7be',
    'copysign|fc4582225c8fa3b41 fc03f1baffa13eba8|fc4582225c8fa3b41',
    'copysign|f3d4f7023c56eb5d9 f4112318dd6b24ab0|f3d4f7023c56eb5d9',
    'copysign|fbcd0b4a875f45a7c f3cb13483d2c8cb7e|f3cd0b4a875f45a7c',
    'copysign|fb0b9f4e20214ee64 fc03821f9c2092e50|fb0b9f4e20214ee64',
    'copysign|fc039cb85798677ff f3ed8259d7f7a3fa7|f4039cb85798677ff',
    'copysign|f39f1cb41c55400c2 fc03404e89050cc62|fb9f1cb41c55400c2',
    'copysign|f40218b3937d8e38c f3e9b60319b007243|f40218b3937d8e38c',
    'copysign|fbffe5146b5c37680 f8a1bb84ddc77fa19|fbffe5146b5c37680',
    'copysign|f4043084b494e7998 f4042e9f9d3c98388|f4043084b494e7998',
    'copysign|f4122066e72faa3d0 fc02f622920b7a14a|fc122066e72faa3d0',
    'copysign|fc010c79e63f68080 f0ee46832cb607757|f4010c79e63f68080',
    'copysign|f7f4bcf140ea42af5 f3f044f00bfc72870|f7f4bcf140ea42af5',
    'copysign|f403a4bf15d958f50 f3d00406a108f3f4c|f403a4bf15d958f50',
    'copysign|f2c4dba5dbcffc5b3 f4121a13afd04da08|f2c4dba5dbcffc5b3',
    'copysign|f2a06284ea18d35ba fc12d11702b65ed3f|faa06284ea18d35ba',
    'copysign|f4034eb59fda6cd9c f40189ed0165e5580|f4034eb59fda6cd9c',
    'copysign|f4014ab74c27ca200 ff21e51dcddfa7d4a|fc014ab74c27ca200',
    'copysign|f401e89ceaa7c4838 f4029e87477c34d28|f401e89ceaa7c4838',
    'copysign|fc04278f307bf0c69 f40304b7c329071c4|f404278f307bf0c69',
    'copysign|f4012fe77e58b3260 f3ff37534779d7640|f4012fe77e58b3260',
    'copysign|f40244932683679e0 f40388c577372a57c|f40244932683679e0',
    'copysign|ff6444d22cec27636 fc0343d998b927eb6|ff6444d22cec27636',
    'copysign|f3d66238afaf97113 fc042dd19f1b81ae2|fbd66238afaf97113',
    'copysign|fbe6684c7be89bb5d f40385ffe3b93a7c8|f3e6684c7be89bb5d',
    'copysign|f40e07d2ecce6d240 f4125ba2bf3e40850|f40e07d2ecce6d240',
    'copysign|fc127e9bae1a0858c fc114662521c99390|fc127e9bae1a0858c',
    'copysign|f04c25b6ed1cef1f4 f3bf0c06b76a4bc70|f04c25b6ed1cef1f4',
    'copysign|f3ae8a0912553f3c7 f1025b0cd2117833a|f3ae8a0912553f3c7',
    'copysign|f40e40d9444f44520 f412cbc0eb0c478b2|f40e40d9444f44520',
    'copysign|fc1172a9603e38d98 f8861ee60cf51a02e|fc1172a9603e38d98',
    'copysign|f40332de4f95dde6c fc02d9190313ec75c|fc0332de4f95dde6c',
    'copysign|fc11a868a5c8d7004 fc0d5e312a81e39e0|fc11a868a5c8d7004',
    'copysign|f322a7838012f8a79 f403d74af7320845c|f322a7838012f8a79',
    'copysign|f1ed35243a1dcc562 fc0d0fbea764009c0|f9ed35243a1dcc562',
    'copysign|f38a5cb14cf585656 f40368862d195d4ce|f38a5cb14cf585656',
    'copysign|f40435234daf92944 fc0f6bd2113a28140|fc0435234daf92944',
    'copysign|feb00a9c5cf8f9712 fc125326f4742a42a|feb00a9c5cf8f9712',
    'copysign|fa801cd9a302c1f85 f40306c88d7e36f20|f2801cd9a302c1f85',
    'copysign|fc1162b5ee35e327c fc0434be001ca1845|fc1162b5ee35e327c',
    'copysign|ff3137e53d0803c81 fbbb8fbc9d86cf017|ff3137e53d0803c81',
    'copysign|fb9fa6ba6a406ac80 fbd91a031740e1fa0|fb9fa6ba6a406ac80',
    'copysign|fbf4661ba8c87f760 fc0316aba20cb1d40|fbf4661ba8c87f760',
    'copysign|fbf0a8f4441f92499 f404039be821c2928|f3f0a8f4441f92499',
    'copysign|fba51f8936c9eedfe f9c80e9eae9cd7e0b|fba51f8936c9eedfe',
    'copysign|f402aa92f2fd76550 fb999bf0ee5844bdf|fc02aa92f2fd76550',
    'copysign|f40275920de2f23d4 f3c98fbe48365bfd9|f40275920de2f23d4',
    'copysign|fc040a06fa516a860 f411176cbf77ee054|f4040a06fa516a860',
    'copysign|f41159d950bba4d10 fc040d20d503b487a|fc1159d950bba4d10',
    'copysign|feeb7ffbf262f717d f4030b84d71cd0168|f6eb7ffbf262f717d',
    'copysign|f4036491a70fe2d58 f4036c49f571cb17c|f4036491a70fe2d58',
    'copysign|f3ffd7960107fbd40 fc0190cfacd106940|fbffd7960107fbd40',
    'fmod|f0000000000000000 f0000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f0000000000000000 f8000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f0000000000000000 f3ff0000000000000|f0000000000000000',
    'fmod|f0000000000000000 fbff0000000000000|f0000000000000000',
    'fmod|f0000000000000000 f4004000000000000|f0000000000000000',
    'fmod|f0000000000000000 fc008000000000000|f0000000000000000',
    'fmod|f0000000000000000 f3fe0000000000000|f0000000000000000',
    'fmod|f0000000000000000 f7ff0000000000000|f0000000000000000',
    'fmod|f0000000000000000 ffff0000000000000|f0000000000000000',
    'fmod|f0000000000000000 nan|nan',
    'fmod|f0000000000000000 f0000000000000001|f0000000000000000',
    'fmod|f0000000000000000 fffefffffffffffff|f0000000000000000',
    'fmod|f8000000000000000 f0000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f8000000000000000 f8000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f8000000000000000 f3ff0000000000000|f8000000000000000',
    'fmod|f8000000000000000 fbff0000000000000|f8000000000000000',
    'fmod|f8000000000000000 f4004000000000000|f8000000000000000',
    'fmod|f8000000000000000 fc008000000000000|f8000000000000000',
    'fmod|f8000000000000000 f3fe0000000000000|f8000000000000000',
    'fmod|f8000000000000000 f7ff0000000000000|f8000000000000000',
    'fmod|f8000000000000000 ffff0000000000000|f8000000000000000',
    'fmod|f8000000000000000 nan|nan',
    'fmod|f8000000000000000 f0000000000000001|f8000000000000000',
    'fmod|f8000000000000000 fffefffffffffffff|f8000000000000000',
    'fmod|f3ff0000000000000 f0000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f3ff0000000000000 f8000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f3ff0000000000000 f3ff0000000000000|f0000000000000000',
    'fmod|f3ff0000000000000 fbff0000000000000|f0000000000000000',
    'fmod|f3ff0000000000000 f4004000000000000|f3ff0000000000000',
    'fmod|f3ff0000000000000 fc008000000000000|f3ff0000000000000',
    'fmod|f3ff0000000000000 f3fe0000000000000|f0000000000000000',
    'fmod|f3ff0000000000000 f7ff0000000000000|f3ff0000000000000',
    'fmod|f3ff0000000000000 ffff0000000000000|f3ff0000000000000',
    'fmod|f3ff0000000000000 nan|nan',
    'fmod|f3ff0000000000000 f0000000000000001|f0000000000000000',
    'fmod|f3ff0000000000000 fffefffffffffffff|f3ff0000000000000',
    'fmod|fbff0000000000000 f0000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|fbff0000000000000 f8000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|fbff0000000000000 f3ff0000000000000|f8000000000000000',
    'fmod|fbff0000000000000 fbff0000000000000|f8000000000000000',
    'fmod|fbff0000000000000 f4004000000000000|fbff0000000000000',
    'fmod|fbff0000000000000 fc008000000000000|fbff0000000000000',
    'fmod|fbff0000000000000 f3fe0000000000000|f8000000000000000',
    'fmod|fbff0000000000000 f7ff0000000000000|fbff0000000000000',
    'fmod|fbff0000000000000 ffff0000000000000|fbff0000000000000',
    'fmod|fbff0000000000000 nan|nan',
    'fmod|fbff0000000000000 f0000000000000001|f8000000000000000',
    'fmod|fbff0000000000000 fffefffffffffffff|fbff0000000000000',
    'fmod|f4004000000000000 f0000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f4004000000000000 f8000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f4004000000000000 f3ff0000000000000|f3fe0000000000000',
    'fmod|f4004000000000000 fbff0000000000000|f3fe0000000000000',
    'fmod|f4004000000000000 f4004000000000000|f0000000000000000',
    'fmod|f4004000000000000 fc008000000000000|f4004000000000000',
    'fmod|f4004000000000000 f3fe0000000000000|f0000000000000000',
    'fmod|f4004000000000000 f7ff0000000000000|f4004000000000000',
    'fmod|f4004000000000000 ffff0000000000000|f4004000000000000',
    'fmod|f4004000000000000 nan|nan',
    'fmod|f4004000000000000 f0000000000000001|f0000000000000000',
    'fmod|f4004000000000000 fffefffffffffffff|f4004000000000000',
    'fmod|fc008000000000000 f0000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|fc008000000000000 f8000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|fc008000000000000 f3ff0000000000000|f8000000000000000',
    'fmod|fc008000000000000 fbff0000000000000|f8000000000000000',
    'fmod|fc008000000000000 f4004000000000000|fbfe0000000000000',
    'fmod|fc008000000000000 fc008000000000000|f8000000000000000',
    'fmod|fc008000000000000 f3fe0000000000000|f8000000000000000',
    'fmod|fc008000000000000 f7ff0000000000000|fc008000000000000',
    'fmod|fc008000000000000 ffff0000000000000|fc008000000000000',
    'fmod|fc008000000000000 nan|nan',
    'fmod|fc008000000000000 f0000000000000001|f8000000000000000',
    'fmod|fc008000000000000 fffefffffffffffff|fc008000000000000',
    'fmod|f3fe0000000000000 f0000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f3fe0000000000000 f8000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f3fe0000000000000 f3ff0000000000000|f3fe0000000000000',
    'fmod|f3fe0000000000000 fbff0000000000000|f3fe0000000000000',
    'fmod|f3fe0000000000000 f4004000000000000|f3fe0000000000000',
    'fmod|f3fe0000000000000 fc008000000000000|f3fe0000000000000',
    'fmod|f3fe0000000000000 f3fe0000000000000|f0000000000000000',
    'fmod|f3fe0000000000000 f7ff0000000000000|f3fe0000000000000',
    'fmod|f3fe0000000000000 ffff0000000000000|f3fe0000000000000',
    'fmod|f3fe0000000000000 nan|nan',
    'fmod|f3fe0000000000000 f0000000000000001|f0000000000000000',
    'fmod|f3fe0000000000000 fffefffffffffffff|f3fe0000000000000',
    'fmod|f7ff0000000000000 f0000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f7ff0000000000000 f8000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f7ff0000000000000 f3ff0000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f7ff0000000000000 fbff0000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f7ff0000000000000 f4004000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f7ff0000000000000 fc008000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f7ff0000000000000 f3fe0000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f7ff0000000000000 f7ff0000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f7ff0000000000000 ffff0000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f7ff0000000000000 nan|nan',
    'fmod|f7ff0000000000000 f0000000000000001|!ValueError:math domain e' +
    'rror',
    'fmod|f7ff0000000000000 fffefffffffffffff|!ValueError:math domain e' +
    'rror',
    'fmod|ffff0000000000000 f0000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|ffff0000000000000 f8000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|ffff0000000000000 f3ff0000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|ffff0000000000000 fbff0000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|ffff0000000000000 f4004000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|ffff0000000000000 fc008000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|ffff0000000000000 f3fe0000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|ffff0000000000000 f7ff0000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|ffff0000000000000 ffff0000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|ffff0000000000000 nan|nan',
    'fmod|ffff0000000000000 f0000000000000001|!ValueError:math domain e' +
    'rror',
    'fmod|ffff0000000000000 fffefffffffffffff|!ValueError:math domain e' +
    'rror',
    'fmod|nan f0000000000000000|nan',
    'fmod|nan f8000000000000000|nan',
    'fmod|nan f3ff0000000000000|nan',
    'fmod|nan fbff0000000000000|nan',
    'fmod|nan f4004000000000000|nan',
    'fmod|nan fc008000000000000|nan',
    'fmod|nan f3fe0000000000000|nan',
    'fmod|nan f7ff0000000000000|nan',
    'fmod|nan ffff0000000000000|nan',
    'fmod|nan nan|nan',
    'fmod|nan f0000000000000001|nan',
    'fmod|nan fffefffffffffffff|nan',
    'fmod|f0000000000000001 f0000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f0000000000000001 f8000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|f0000000000000001 f3ff0000000000000|f0000000000000001',
    'fmod|f0000000000000001 fbff0000000000000|f0000000000000001',
    'fmod|f0000000000000001 f4004000000000000|f0000000000000001',
    'fmod|f0000000000000001 fc008000000000000|f0000000000000001',
    'fmod|f0000000000000001 f3fe0000000000000|f0000000000000001',
    'fmod|f0000000000000001 f7ff0000000000000|f0000000000000001',
    'fmod|f0000000000000001 ffff0000000000000|f0000000000000001',
    'fmod|f0000000000000001 nan|nan',
    'fmod|f0000000000000001 f0000000000000001|f0000000000000000',
    'fmod|f0000000000000001 fffefffffffffffff|f0000000000000001',
    'fmod|fffefffffffffffff f0000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|fffefffffffffffff f8000000000000000|!ValueError:math domain e' +
    'rror',
    'fmod|fffefffffffffffff f3ff0000000000000|f8000000000000000',
    'fmod|fffefffffffffffff fbff0000000000000|f8000000000000000',
    'fmod|fffefffffffffffff f4004000000000000|fbfe0000000000000',
    'fmod|fffefffffffffffff fc008000000000000|fc000000000000000',
    'fmod|fffefffffffffffff f3fe0000000000000|f8000000000000000',
    'fmod|fffefffffffffffff f7ff0000000000000|fffefffffffffffff',
    'fmod|fffefffffffffffff ffff0000000000000|fffefffffffffffff',
    'fmod|fffefffffffffffff nan|nan',
    'fmod|fffefffffffffffff f0000000000000001|f8000000000000000',
    'fmod|fffefffffffffffff fffefffffffffffff|f8000000000000000',
    'fmod|fc12acffce64ff24a f24cb2f5d63e76a4b|fa4c7d50d0a556649',
    'fmod|fc026b84ce736da88 fc10759017ba81dbc|fc026b84ce736da88',
    'fmod|fbe8d2d070d85d5b2 fc02efc304e215c10|fbe8d2d070d85d5b2',
    'fmod|f2ed0ad3ebd25cc3e f4038b6f40b4a90d0|f2ed0ad3ebd25cc3e',
    'fmod|fc040af5fc87dae8c f86b6d17848830a65|f869b3e1bc8063118',
    'fmod|f40184cb7d9d00610 f4127851487d6180a|f40184cb7d9d00610',
    'fmod|f40feb6d42d886140 fc03d8689a2fac0b2|f403a787c71656df8',
    'fmod|fc10f57291eda6fc0 fc03e381221c7903a|fbfd2868fbd5ec800',
    'fmod|f40e6403155170a70 fc03f7a03422d8235|f4036e23da918866d',
    'fmod|f411a285acf44f198 f63243833575ad068|f411a285acf44f198',
    'fmod|fc0f53df27f3e5d98 fc020c228c0027c74|fc016fa484dbab668',
    'fmod|f3dd3440e593bd8f1 f51322b95a9e37efe|f3dd3440e593bd8f1',
    'fmod|f3cc250caa8f661f7 f34d4f1e8348a7239|f34ccff7755325974',
    'fmod|f401fdc4fa5dbdd30 fc0e10e37ad0bd8f0|f401fdc4fa5dbdd30',
    'fmod|fc02baf273c9a6c80 fc032d0273cae963a|fc02baf273c9a6c80',
    'fmod|f401d80cdc827a248 f412b41d822c58a7c|f401d80cdc827a248',
    'fmod|f3c90a45e1fa91035 fbcfc00f20f2463cb|f3c90a45e1fa91035',
    'fmod|f0241890698bfc436 f4037f87b072ead52|f0241890698bfc436',
    'fmod|f3413809fb8af93c6 fbea631c2f16e2c2e|f3413809fb8af93c6',
    'fmod|f3d9e20a0eb5089e7 f3fff45e711e4f100|f3d9e20a0eb5089e7',
    'fmod|f3838b4f7504cafdd f40316bb994ec9d0a|f3838b4f7504cafdd',
    'fmod|fc03a59067d39b6a8 f4a40d4730f3b64a9|fc03a59067d39b6a8',
    'fmod|fc03a19fd592c8674 f4021b88793896848|fc020c2eb8b463c58',
    'fmod|f1e16d1550c857edc fc01709cbc17a7858|f1e16d1550c857edc',
    'fmod|f403b8b25ebe06b28 fbf2bd68ba51bcdbb|f3f0fd08321f690a4',
    'fmod|f40141d8eaa6f56c0 f4040cdb1220edc8c|f40141d8eaa6f56c0',
    'fmod|fbb4272a85817e449 f4041a8b0dd64f736|fbb4272a85817e449',
    'fmod|f4023aee9ab8af7a0 f412a94ef98a2a9d4|f4023aee9ab8af7a0',
    'fmod|f40415f49ba717fa6 fd42c2e08abf91cd5|f40415f49ba717fa6',
    'fmod|f402dbdd63d55f718 fc041a4605beeb0d1|f402dbdd63d55f718',
    'fmod|fc124f92830c588a6 fe2e3b169b796b1a2|fc124f92830c588a6',
    'fmod|f403fe0feb331d2bc f841db921f92cd6ca|f03fa7672aeec03f8',
    'fmod|f3ffe657faa7b5500 f611781fde71cc9f7|f3ffe657faa7b5500',
    'fmod|fc0fa6ab8672fa040 fbe7aafbe88beb641|fbe62d0210d9b5584',
    'fmod|f2d20ab05f2c51127 fe5f36d933c656510|f2d20ab05f2c51127',
    'fmod|fc042e542a0148d47 fc0336e5d85525b2c|fc0325c27bad6bf62',
    'fmod|fc031db21d48e5151 fc02552fb60c620c8|fc01cc69090ad03b4',
    'fmod|f40425a9f4a1221dc f403af22cd0e35f60|f402386238681c8b0',
    'fmod|f403cfd04db977920 fc00cfd68fdb7b620|f400cfa47ecb5ce20',
    'fmod|f403019455c7d0dda fc0432b518dc073da|f403019455c7d0dda',
    'fmod|fc009cff99b9253b0 fb6d7fcf67ee03323|fb6b840eccf539a30',
    'fmod|f403337b013cee540 f40211a5d5002e83c|f4000ea961e5fe820',
    'fmod|f40214424b87cf748 f3efebf6e8c92e3e5|f3efe6d88ed5746f3',
    'fmod|fc02fe9dc9c8b4066 f3d0ff8701f8ea9f1|fbcda1b7abf098210',
    'fmod|fba831baf9cb7ebd3 fc1281c8a54165db4|fba831baf9cb7ebd3',
    'fmod|fc03491bc784b41f0 f411aeff62fbeaccc|fc03491bc784b41f0',
    'fmod|f4118c3f56e4171a4 fc104f1f446257200|f40ee900940dffd20',
    'fmod|f403046050e41d748 f410b891cc2d7bcb8|f403046050e41d748',
    'fmod|fc0220ef3adeffcd8 f3fbdb0dfecebce00|fbfb9467cb5117600',
    'fmod|f3e90416ab9680589 f3dc577e49141ac1f|f3dc2bfc5efad38fa',
    'fmod|f3f6bf9d5b882e1f1 fc039ed6a7ea77eb0|f3f6bf9d5b882e1f1',
    'fmod|fbea9328b11481a7c fd0b91e2a80b0b56f|fbea9328b11481a7c',
    'fmod|fc034d174c55af0ee fbb27ea5f935b10d2|fbb236013a2a509dc',
    'fmod|f400ef9f3baa1eb50 f403eed16dfb22ea0|f400ef9f3baa1eb50',
    'fmod|fbf14ddc453c2c4d7 fbcc1e3e7f4d1b2fc|fbcc0d98b181ddb5c',
    'fmod|ff4d35286d19b421c f4035a462f1878dbc|fc026624d3c6411e0',
    'fmod|f3d1d34457d1bc1ff f40432f4eb66efb96|f3d1d34457d1bc1ff',
    'fmod|f0d2e3ed7e553465e ff9c1eb1c71e3b606|f0d2e3ed7e553465e',
    'fmod|fc10ff167cf1fee9c fbdc77db44f50ee6c|fbda3334def50b3f0',
    'fmod|fc8147c3caf482e9e fc02ad7509e0caf68|fc0040853ffc5cc80',
    'remainder|f0000000000000000 f0000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f0000000000000000 f8000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f0000000000000000 f3ff0000000000000|f0000000000000000',
    'remainder|f0000000000000000 fbff0000000000000|f0000000000000000',
    'remainder|f0000000000000000 f4004000000000000|f0000000000000000',
    'remainder|f0000000000000000 fc008000000000000|f0000000000000000',
    'remainder|f0000000000000000 f3fe0000000000000|f0000000000000000',
    'remainder|f0000000000000000 f7ff0000000000000|f0000000000000000',
    'remainder|f0000000000000000 ffff0000000000000|f0000000000000000',
    'remainder|f0000000000000000 nan|nan',
    'remainder|f0000000000000000 f0000000000000001|f0000000000000000',
    'remainder|f0000000000000000 fffefffffffffffff|f0000000000000000',
    'remainder|f8000000000000000 f0000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f8000000000000000 f8000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f8000000000000000 f3ff0000000000000|f8000000000000000',
    'remainder|f8000000000000000 fbff0000000000000|f8000000000000000',
    'remainder|f8000000000000000 f4004000000000000|f8000000000000000',
    'remainder|f8000000000000000 fc008000000000000|f8000000000000000',
    'remainder|f8000000000000000 f3fe0000000000000|f8000000000000000',
    'remainder|f8000000000000000 f7ff0000000000000|f8000000000000000',
    'remainder|f8000000000000000 ffff0000000000000|f8000000000000000',
    'remainder|f8000000000000000 nan|nan',
    'remainder|f8000000000000000 f0000000000000001|f8000000000000000',
    'remainder|f8000000000000000 fffefffffffffffff|f8000000000000000',
    'remainder|f3ff0000000000000 f0000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f3ff0000000000000 f8000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f3ff0000000000000 f3ff0000000000000|f0000000000000000',
    'remainder|f3ff0000000000000 fbff0000000000000|f0000000000000000',
    'remainder|f3ff0000000000000 f4004000000000000|f3ff0000000000000',
    'remainder|f3ff0000000000000 fc008000000000000|f3ff0000000000000',
    'remainder|f3ff0000000000000 f3fe0000000000000|f0000000000000000',
    'remainder|f3ff0000000000000 f7ff0000000000000|f3ff0000000000000',
    'remainder|f3ff0000000000000 ffff0000000000000|f3ff0000000000000',
    'remainder|f3ff0000000000000 nan|nan',
    'remainder|f3ff0000000000000 f0000000000000001|f0000000000000000',
    'remainder|f3ff0000000000000 fffefffffffffffff|f3ff0000000000000',
    'remainder|fbff0000000000000 f0000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|fbff0000000000000 f8000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|fbff0000000000000 f3ff0000000000000|f8000000000000000',
    'remainder|fbff0000000000000 fbff0000000000000|f8000000000000000',
    'remainder|fbff0000000000000 f4004000000000000|fbff0000000000000',
    'remainder|fbff0000000000000 fc008000000000000|fbff0000000000000',
    'remainder|fbff0000000000000 f3fe0000000000000|f8000000000000000',
    'remainder|fbff0000000000000 f7ff0000000000000|fbff0000000000000',
    'remainder|fbff0000000000000 ffff0000000000000|fbff0000000000000',
    'remainder|fbff0000000000000 nan|nan',
    'remainder|fbff0000000000000 f0000000000000001|f8000000000000000',
    'remainder|fbff0000000000000 fffefffffffffffff|fbff0000000000000',
    'remainder|f4004000000000000 f0000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f4004000000000000 f8000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f4004000000000000 f3ff0000000000000|f3fe0000000000000',
    'remainder|f4004000000000000 fbff0000000000000|f3fe0000000000000',
    'remainder|f4004000000000000 f4004000000000000|f0000000000000000',
    'remainder|f4004000000000000 fc008000000000000|fbfe0000000000000',
    'remainder|f4004000000000000 f3fe0000000000000|f0000000000000000',
    'remainder|f4004000000000000 f7ff0000000000000|f4004000000000000',
    'remainder|f4004000000000000 ffff0000000000000|f4004000000000000',
    'remainder|f4004000000000000 nan|nan',
    'remainder|f4004000000000000 f0000000000000001|f0000000000000000',
    'remainder|f4004000000000000 fffefffffffffffff|f4004000000000000',
    'remainder|fc008000000000000 f0000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|fc008000000000000 f8000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|fc008000000000000 f3ff0000000000000|f8000000000000000',
    'remainder|fc008000000000000 fbff0000000000000|f8000000000000000',
    'remainder|fc008000000000000 f4004000000000000|fbfe0000000000000',
    'remainder|fc008000000000000 fc008000000000000|f8000000000000000',
    'remainder|fc008000000000000 f3fe0000000000000|f8000000000000000',
    'remainder|fc008000000000000 f7ff0000000000000|fc008000000000000',
    'remainder|fc008000000000000 ffff0000000000000|fc008000000000000',
    'remainder|fc008000000000000 nan|nan',
    'remainder|fc008000000000000 f0000000000000001|f8000000000000000',
    'remainder|fc008000000000000 fffefffffffffffff|fc008000000000000',
    'remainder|f3fe0000000000000 f0000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f3fe0000000000000 f8000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f3fe0000000000000 f3ff0000000000000|f3fe0000000000000',
    'remainder|f3fe0000000000000 fbff0000000000000|f3fe0000000000000',
    'remainder|f3fe0000000000000 f4004000000000000|f3fe0000000000000',
    'remainder|f3fe0000000000000 fc008000000000000|f3fe0000000000000',
    'remainder|f3fe0000000000000 f3fe0000000000000|f0000000000000000',
    'remainder|f3fe0000000000000 f7ff0000000000000|f3fe0000000000000',
    'remainder|f3fe0000000000000 ffff0000000000000|f3fe0000000000000',
    'remainder|f3fe0000000000000 nan|nan',
    'remainder|f3fe0000000000000 f0000000000000001|f0000000000000000',
    'remainder|f3fe0000000000000 fffefffffffffffff|f3fe0000000000000',
    'remainder|f7ff0000000000000 f0000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f7ff0000000000000 f8000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f7ff0000000000000 f3ff0000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f7ff0000000000000 fbff0000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f7ff0000000000000 f4004000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f7ff0000000000000 fc008000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f7ff0000000000000 f3fe0000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f7ff0000000000000 f7ff0000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f7ff0000000000000 ffff0000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f7ff0000000000000 nan|nan',
    'remainder|f7ff0000000000000 f0000000000000001|!ValueError:math dom' +
    'ain error',
    'remainder|f7ff0000000000000 fffefffffffffffff|!ValueError:math dom' +
    'ain error',
    'remainder|ffff0000000000000 f0000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|ffff0000000000000 f8000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|ffff0000000000000 f3ff0000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|ffff0000000000000 fbff0000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|ffff0000000000000 f4004000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|ffff0000000000000 fc008000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|ffff0000000000000 f3fe0000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|ffff0000000000000 f7ff0000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|ffff0000000000000 ffff0000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|ffff0000000000000 nan|nan',
    'remainder|ffff0000000000000 f0000000000000001|!ValueError:math dom' +
    'ain error',
    'remainder|ffff0000000000000 fffefffffffffffff|!ValueError:math dom' +
    'ain error',
    'remainder|nan f0000000000000000|nan',
    'remainder|nan f8000000000000000|nan',
    'remainder|nan f3ff0000000000000|nan',
    'remainder|nan fbff0000000000000|nan',
    'remainder|nan f4004000000000000|nan',
    'remainder|nan fc008000000000000|nan',
    'remainder|nan f3fe0000000000000|nan',
    'remainder|nan f7ff0000000000000|nan',
    'remainder|nan ffff0000000000000|nan',
    'remainder|nan nan|nan',
    'remainder|nan f0000000000000001|nan',
    'remainder|nan fffefffffffffffff|nan',
    'remainder|f0000000000000001 f0000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f0000000000000001 f8000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|f0000000000000001 f3ff0000000000000|f0000000000000001',
    'remainder|f0000000000000001 fbff0000000000000|f0000000000000001',
    'remainder|f0000000000000001 f4004000000000000|f0000000000000001',
    'remainder|f0000000000000001 fc008000000000000|f0000000000000001',
    'remainder|f0000000000000001 f3fe0000000000000|f0000000000000001',
    'remainder|f0000000000000001 f7ff0000000000000|f0000000000000001',
    'remainder|f0000000000000001 ffff0000000000000|f0000000000000001',
    'remainder|f0000000000000001 nan|nan',
    'remainder|f0000000000000001 f0000000000000001|f0000000000000000',
    'remainder|f0000000000000001 fffefffffffffffff|f0000000000000001',
    'remainder|fffefffffffffffff f0000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|fffefffffffffffff f8000000000000000|!ValueError:math dom' +
    'ain error',
    'remainder|fffefffffffffffff f3ff0000000000000|f8000000000000000',
    'remainder|fffefffffffffffff fbff0000000000000|f8000000000000000',
    'remainder|fffefffffffffffff f4004000000000000|fbfe0000000000000',
    'remainder|fffefffffffffffff fc008000000000000|f3ff0000000000000',
    'remainder|fffefffffffffffff f3fe0000000000000|f8000000000000000',
    'remainder|fffefffffffffffff f7ff0000000000000|fffefffffffffffff',
    'remainder|fffefffffffffffff ffff0000000000000|fffefffffffffffff',
    'remainder|fffefffffffffffff nan|nan',
    'remainder|fffefffffffffffff f0000000000000001|f8000000000000000',
    'remainder|fffefffffffffffff fffefffffffffffff|f8000000000000000',
    'remainder|f40ece93f2ace0a13 fc0415adddad8baa7|fc0146e49811c8730',
    'remainder|fdc151718e2e1a764 f402923a07780bdb0|f40007df2e18bae40',
    'remainder|fc10368b48abfc640 f403c566e905ddbfc|f400ebff20364e2a0',
    'remainder|fc12642fa034a29da f6873296ec7759d93|fc12642fa034a29da',
    'remainder|f4041a3e2cf7326f6 f6c87733fce5181eb|f4041a3e2cf7326f6',
    'remainder|f0eb7f142a55b2399 f40360fd2c2b89d82|f0eb7f142a55b2399',
    'remainder|f3a31785694b3c044 f64e78e6a309cf24a|f3a31785694b3c044',
    'remainder|fc12454fe58298050 fc03be175bea69475|fbffe558b2f676c80',
    'remainder|fb96001da3fa78b50 fc122fb6154d86d48|fb96001da3fa78b50',
    'remainder|fbb4ef45b0d4a4607 fc0417f9dcb57ad9e|fbb4ef45b0d4a4607',
    'remainder|f4128d4b9d10b4fb0 fc12cdfb424cf35bc|fc1002be94f0f9830',
    'remainder|f412439cdb6ff500c fc0335aef8045d258|fc003dd1e9958f580',
    'remainder|fc03fda56442d1e5c fc116c3e9bf4874a6|fc03fda56442d1e5c',
    'remainder|f403fdfb95dd4429c f3e3ab5666ef8dd97|f3e11a6355dd8e34c',
    'remainder|f41244f17a4fa247e f3e316d1dfad50167|f3de6bf5413570840',
    'remainder|fbff70e3becf3d280 f4031a160e08fab8c|fbff70e3becf3d280',
    'remainder|f403ed670fabd0710 fc038fdd139e04804|f4017627f0372fc30',
    'remainder|fc034300cea047d96 fbda2ccc4ba73e198|fbd84572e09bed380',
    'remainder|f64e63673d708d7ab fbddb16e087af32d9|f3dc100bd69b430c4',
    'remainder|f4031095cb303cb48 fd4a03335cc874e3d|f4031095cb303cb48',
    'remainder|f4043e6e27ad1ac0a fc03b61c8579a7cc6|f4028d7f93c11b69c',
    'remainder|f3eb08ffd136d7bd6 f3bc758899a236978|fbbb4ac53f87d0780',
    'remainder|f4037cc3418d81f7c f403ba49057eb98d8|fc00ec2e1f89bcae0',
    'remainder|fbc612db710adbc2b fbe127c1a85f5365c|fbc612db710adbc2b',
    'remainder|f80000008cd5cdaeb f4031ae03741fa036|f80000008cd5cdaeb',
    'remainder|f3bfbdc9a2368738d f4037873ee8d7846a|f3bfbdc9a2368738d',
    'remainder|fc038fd3b59d83b00 f3284e53922970a2c|f327440b487685b38',
    'remainder|f4043ea279160a18a f402bde3249eb5eb0|fbfff8fc4c1fcaf40',
    'remainder|fa574f099bf3c2e35 fc0382c02d9a26d9a|fa574f099bf3c2e35',
    'remainder|fc0315cacc32441a3 f87a75c8048953ee1|f0793aef978cf4f62',
    'remainder|fc03a9bd3223a95b1 fba40e5b21855c9f6|fba2dd6ac56251c58',
    'remainder|f3de6f5a1be7e33ac f3f11af7f8d7e3c4f|f3de6f5a1be7e33ac',
    'remainder|f3c23804032fade9b f403299f04e4e158c|f3c23804032fade9b',
    'remainder|fc112f625653886c0 f093429fec323d285|f8923df4181c43cb4',
    'remainder|fc117ea773d515a8a fc114cb02f37c6928|fc0e8fba24ea78b10',
    'remainder|fc04279815c55cbba fbeaf981d2d218722|f3e830ab1e6747aa0',
    'remainder|fbaa2b4c5ad8537bf f3bf18ba94a07b2ff|fbaa2b4c5ad8537bf',
    'remainder|fb47358839660667a f16e225c7462cc72a|f16c897a99220af38',
    'remainder|f661ddc0ee4fb8a3e f3b3301badace95d6|f3b03217315d23b50',
    'remainder|fbcf3d1e5ac1bcc63 f410311039550bb10|fbcf3d1e5ac1bcc63',
    'remainder|f410ebae0efa4ecd0 f58b67ae9182f0151|f410ebae0efa4ecd0',
    'remainder|fbd464a86310ac16b fe1e27608a65ec602|fbd464a86310ac16b',
    'remainder|fc040bd8afd95ee99 f400171ddcd957040|fbfe8b2c336755740',
    'remainder|f3fa678a1957093d7 fc03694c9d27e2c98|f3fa678a1957093d7',
    'remainder|fdefc532928b92f40 fbbb97f725a57ac20|fbb96e48475695c80',
    'remainder|f4003da58c7625800 f4035139e93741d1e|f4003da58c7625800',
    'remainder|f401f2b27cda2fde8 f3a3abfd15108d1ee|f39b1477e24c21c00',
    'remainder|f4119547025f325f0 fc018d65ec92abcd0|f400333a34a87d920',
    'remainder|f31305c1f8675c052 f411a9f311cf362a4|f31305c1f8675c052',
    'remainder|fc030a45e4f6e8e66 fc03bf3418de2f4b3|f40269dc67ce8cc9a',
    'remainder|f4c4b64cd884a8fbb f4033f94d4969cfe4|f40235d0806edeb50',
    'remainder|fc03afbf77053c27f fcd339f7d0648fea5|fc03afbf77053c27f',
    'remainder|fbdc8075e455a5b2f fdb6a5a1ca4abc4b1|fbdc8075e455a5b2f',
    'remainder|fbc5f816c5c7795bf f41039dabb19d9c00|fbc5f816c5c7795bf',
    'remainder|f4350800053f0ad68 fc03ec9fba39e0186|fc0254de3861ee04c',
    'remainder|fc11be482ca38e2ac fc0373b04564c8790|fbff9d46afd9de800',
    'remainder|fc03b2649af7c60e8 f4020091521d6b298|fc008c54fe5d2a820',
    'remainder|fc0dea7790e0a5660 fc12aa8a36257baab|fc0dea7790e0a5660',
    'remainder|fc44449bac1b0c54f fc040d02098900d8e|fc00e8b80c44ec600',
    'remainder|fc0318dbdadf596c8 fbebb966665457f05|fbe846b53b3641190',
    'nextafter|f0000000000000000 f0000000000000000|f0000000000000000',
    'nextafter|f0000000000000000 f8000000000000000|f8000000000000000',
    'nextafter|f0000000000000000 f3ff0000000000000|f0000000000000001',
    'nextafter|f0000000000000000 fbff0000000000000|f8000000000000001',
    'nextafter|f0000000000000000 f4004000000000000|f0000000000000001',
    'nextafter|f0000000000000000 fc008000000000000|f8000000000000001',
    'nextafter|f0000000000000000 f3fe0000000000000|f0000000000000001',
    'nextafter|f0000000000000000 f7ff0000000000000|f0000000000000001',
    'nextafter|f0000000000000000 ffff0000000000000|f8000000000000001',
    'nextafter|f0000000000000000 nan|nan',
    'nextafter|f0000000000000000 f0000000000000001|f0000000000000001',
    'nextafter|f0000000000000000 fffefffffffffffff|f8000000000000001',
    'nextafter|f8000000000000000 f0000000000000000|f0000000000000000',
    'nextafter|f8000000000000000 f8000000000000000|f8000000000000000',
    'nextafter|f8000000000000000 f3ff0000000000000|f0000000000000001',
    'nextafter|f8000000000000000 fbff0000000000000|f8000000000000001',
    'nextafter|f8000000000000000 f4004000000000000|f0000000000000001',
    'nextafter|f8000000000000000 fc008000000000000|f8000000000000001',
    'nextafter|f8000000000000000 f3fe0000000000000|f0000000000000001',
    'nextafter|f8000000000000000 f7ff0000000000000|f0000000000000001',
    'nextafter|f8000000000000000 ffff0000000000000|f8000000000000001',
    'nextafter|f8000000000000000 nan|nan',
    'nextafter|f8000000000000000 f0000000000000001|f0000000000000001',
    'nextafter|f8000000000000000 fffefffffffffffff|f8000000000000001',
    'nextafter|f3ff0000000000000 f0000000000000000|f3fefffffffffffff',
    'nextafter|f3ff0000000000000 f8000000000000000|f3fefffffffffffff',
    'nextafter|f3ff0000000000000 f3ff0000000000000|f3ff0000000000000',
    'nextafter|f3ff0000000000000 fbff0000000000000|f3fefffffffffffff',
    'nextafter|f3ff0000000000000 f4004000000000000|f3ff0000000000001',
    'nextafter|f3ff0000000000000 fc008000000000000|f3fefffffffffffff',
    'nextafter|f3ff0000000000000 f3fe0000000000000|f3fefffffffffffff',
    'nextafter|f3ff0000000000000 f7ff0000000000000|f3ff0000000000001',
    'nextafter|f3ff0000000000000 ffff0000000000000|f3fefffffffffffff',
    'nextafter|f3ff0000000000000 nan|nan',
    'nextafter|f3ff0000000000000 f0000000000000001|f3fefffffffffffff',
    'nextafter|f3ff0000000000000 fffefffffffffffff|f3fefffffffffffff',
    'nextafter|fbff0000000000000 f0000000000000000|fbfefffffffffffff',
    'nextafter|fbff0000000000000 f8000000000000000|fbfefffffffffffff',
    'nextafter|fbff0000000000000 f3ff0000000000000|fbfefffffffffffff',
    'nextafter|fbff0000000000000 fbff0000000000000|fbff0000000000000',
    'nextafter|fbff0000000000000 f4004000000000000|fbfefffffffffffff',
    'nextafter|fbff0000000000000 fc008000000000000|fbff0000000000001',
    'nextafter|fbff0000000000000 f3fe0000000000000|fbfefffffffffffff',
    'nextafter|fbff0000000000000 f7ff0000000000000|fbfefffffffffffff',
    'nextafter|fbff0000000000000 ffff0000000000000|fbff0000000000001',
    'nextafter|fbff0000000000000 nan|nan',
    'nextafter|fbff0000000000000 f0000000000000001|fbfefffffffffffff',
    'nextafter|fbff0000000000000 fffefffffffffffff|fbff0000000000001',
    'nextafter|f4004000000000000 f0000000000000000|f4003ffffffffffff',
    'nextafter|f4004000000000000 f8000000000000000|f4003ffffffffffff',
    'nextafter|f4004000000000000 f3ff0000000000000|f4003ffffffffffff',
    'nextafter|f4004000000000000 fbff0000000000000|f4003ffffffffffff',
    'nextafter|f4004000000000000 f4004000000000000|f4004000000000000',
    'nextafter|f4004000000000000 fc008000000000000|f4003ffffffffffff',
    'nextafter|f4004000000000000 f3fe0000000000000|f4003ffffffffffff',
    'nextafter|f4004000000000000 f7ff0000000000000|f4004000000000001',
    'nextafter|f4004000000000000 ffff0000000000000|f4003ffffffffffff',
    'nextafter|f4004000000000000 nan|nan',
    'nextafter|f4004000000000000 f0000000000000001|f4003ffffffffffff',
    'nextafter|f4004000000000000 fffefffffffffffff|f4003ffffffffffff',
    'nextafter|fc008000000000000 f0000000000000000|fc007ffffffffffff',
    'nextafter|fc008000000000000 f8000000000000000|fc007ffffffffffff',
    'nextafter|fc008000000000000 f3ff0000000000000|fc007ffffffffffff',
    'nextafter|fc008000000000000 fbff0000000000000|fc007ffffffffffff',
    'nextafter|fc008000000000000 f4004000000000000|fc007ffffffffffff',
    'nextafter|fc008000000000000 fc008000000000000|fc008000000000000',
    'nextafter|fc008000000000000 f3fe0000000000000|fc007ffffffffffff',
    'nextafter|fc008000000000000 f7ff0000000000000|fc007ffffffffffff',
    'nextafter|fc008000000000000 ffff0000000000000|fc008000000000001',
    'nextafter|fc008000000000000 nan|nan',
    'nextafter|fc008000000000000 f0000000000000001|fc007ffffffffffff',
    'nextafter|fc008000000000000 fffefffffffffffff|fc008000000000001',
    'nextafter|f3fe0000000000000 f0000000000000000|f3fdfffffffffffff',
    'nextafter|f3fe0000000000000 f8000000000000000|f3fdfffffffffffff',
    'nextafter|f3fe0000000000000 f3ff0000000000000|f3fe0000000000001',
    'nextafter|f3fe0000000000000 fbff0000000000000|f3fdfffffffffffff',
    'nextafter|f3fe0000000000000 f4004000000000000|f3fe0000000000001',
    'nextafter|f3fe0000000000000 fc008000000000000|f3fdfffffffffffff',
    'nextafter|f3fe0000000000000 f3fe0000000000000|f3fe0000000000000',
    'nextafter|f3fe0000000000000 f7ff0000000000000|f3fe0000000000001',
    'nextafter|f3fe0000000000000 ffff0000000000000|f3fdfffffffffffff',
    'nextafter|f3fe0000000000000 nan|nan',
    'nextafter|f3fe0000000000000 f0000000000000001|f3fdfffffffffffff',
    'nextafter|f3fe0000000000000 fffefffffffffffff|f3fdfffffffffffff',
    'nextafter|f7ff0000000000000 f0000000000000000|f7fefffffffffffff',
    'nextafter|f7ff0000000000000 f8000000000000000|f7fefffffffffffff',
    'nextafter|f7ff0000000000000 f3ff0000000000000|f7fefffffffffffff',
    'nextafter|f7ff0000000000000 fbff0000000000000|f7fefffffffffffff',
    'nextafter|f7ff0000000000000 f4004000000000000|f7fefffffffffffff',
    'nextafter|f7ff0000000000000 fc008000000000000|f7fefffffffffffff',
    'nextafter|f7ff0000000000000 f3fe0000000000000|f7fefffffffffffff',
    'nextafter|f7ff0000000000000 f7ff0000000000000|f7ff0000000000000',
    'nextafter|f7ff0000000000000 ffff0000000000000|f7fefffffffffffff',
    'nextafter|f7ff0000000000000 nan|nan',
    'nextafter|f7ff0000000000000 f0000000000000001|f7fefffffffffffff',
    'nextafter|f7ff0000000000000 fffefffffffffffff|f7fefffffffffffff',
    'nextafter|ffff0000000000000 f0000000000000000|fffefffffffffffff',
    'nextafter|ffff0000000000000 f8000000000000000|fffefffffffffffff',
    'nextafter|ffff0000000000000 f3ff0000000000000|fffefffffffffffff',
    'nextafter|ffff0000000000000 fbff0000000000000|fffefffffffffffff',
    'nextafter|ffff0000000000000 f4004000000000000|fffefffffffffffff',
    'nextafter|ffff0000000000000 fc008000000000000|fffefffffffffffff',
    'nextafter|ffff0000000000000 f3fe0000000000000|fffefffffffffffff',
    'nextafter|ffff0000000000000 f7ff0000000000000|fffefffffffffffff',
    'nextafter|ffff0000000000000 ffff0000000000000|ffff0000000000000',
    'nextafter|ffff0000000000000 nan|nan',
    'nextafter|ffff0000000000000 f0000000000000001|fffefffffffffffff',
    'nextafter|ffff0000000000000 fffefffffffffffff|fffefffffffffffff',
    'nextafter|nan f0000000000000000|nan',
    'nextafter|nan f8000000000000000|nan',
    'nextafter|nan f3ff0000000000000|nan',
    'nextafter|nan fbff0000000000000|nan',
    'nextafter|nan f4004000000000000|nan',
    'nextafter|nan fc008000000000000|nan',
    'nextafter|nan f3fe0000000000000|nan',
    'nextafter|nan f7ff0000000000000|nan',
    'nextafter|nan ffff0000000000000|nan',
    'nextafter|nan nan|nan',
    'nextafter|nan f0000000000000001|nan',
    'nextafter|nan fffefffffffffffff|nan',
    'nextafter|f0000000000000001 f0000000000000000|f0000000000000000',
    'nextafter|f0000000000000001 f8000000000000000|f0000000000000000',
    'nextafter|f0000000000000001 f3ff0000000000000|f0000000000000002',
    'nextafter|f0000000000000001 fbff0000000000000|f0000000000000000',
    'nextafter|f0000000000000001 f4004000000000000|f0000000000000002',
    'nextafter|f0000000000000001 fc008000000000000|f0000000000000000',
    'nextafter|f0000000000000001 f3fe0000000000000|f0000000000000002',
    'nextafter|f0000000000000001 f7ff0000000000000|f0000000000000002',
    'nextafter|f0000000000000001 ffff0000000000000|f0000000000000000',
    'nextafter|f0000000000000001 nan|nan',
    'nextafter|f0000000000000001 f0000000000000001|f0000000000000001',
    'nextafter|f0000000000000001 fffefffffffffffff|f0000000000000000',
    'nextafter|fffefffffffffffff f0000000000000000|fffeffffffffffffe',
    'nextafter|fffefffffffffffff f8000000000000000|fffeffffffffffffe',
    'nextafter|fffefffffffffffff f3ff0000000000000|fffeffffffffffffe',
    'nextafter|fffefffffffffffff fbff0000000000000|fffeffffffffffffe',
    'nextafter|fffefffffffffffff f4004000000000000|fffeffffffffffffe',
    'nextafter|fffefffffffffffff fc008000000000000|fffeffffffffffffe',
    'nextafter|fffefffffffffffff f3fe0000000000000|fffeffffffffffffe',
    'nextafter|fffefffffffffffff f7ff0000000000000|fffeffffffffffffe',
    'nextafter|fffefffffffffffff ffff0000000000000|ffff0000000000000',
    'nextafter|fffefffffffffffff nan|nan',
    'nextafter|fffefffffffffffff f0000000000000001|fffeffffffffffffe',
    'nextafter|fffefffffffffffff fffefffffffffffff|fffefffffffffffff',
    'nextafter|fbfdbfd3aec12fa00 f4128e0d6d5d8fd72|fbfdbfd3aec12f9ff',
    'nextafter|fbbbcc91ab2bdec71 fc03dd7a73adb9526|fbbbcc91ab2bdec72',
    'nextafter|f3c932f9539118a4b f41010b17f0614320|f3c932f9539118a4c',
    'nextafter|f3debbafc96867dbc fcf7c549d6aa2ed75|f3debbafc96867dbb',
    'nextafter|f3cfc22fbc3dd0e2f fc123ab94d0808ebc|f3cfc22fbc3dd0e2e',
    'nextafter|f4c65ef7d9665ecac fc95796e5a7883b06|f4c65ef7d9665ecab',
    'nextafter|f3e4405721cbd51d5 fc12d3ee65d93a9dd|f3e4405721cbd51d4',
    'nextafter|f3bb06fed0b0fb7da f40dec39529bb1ca0|f3bb06fed0b0fb7db',
    'nextafter|fc0f53887ac01a960 fc040016ffb39c576|fc0f53887ac01a95f',
    'nextafter|ffb58ad3c02277f74 fc03472d47cee7ffa|ffb58ad3c02277f73',
    'nextafter|fa37b0e13af089022 f40fe4159776b96e0|fa37b0e13af089021',
    'nextafter|fc043291a9d919d0e f4038cdbd1b1366b0|fc043291a9d919d0d',
    'nextafter|f4031de2293bfc202 fae341493c55dabb6|f4031de2293bfc201',
    'nextafter|f3ab198b98e6e6ccc fc0353d1e46d3785e|f3ab198b98e6e6ccb',
    'nextafter|fe64b3dc9142791e8 f3db97ef0b1b87956|fe64b3dc9142791e7',
    'nextafter|fc03f15deff41676a f82545d383d8ea0db|fc03f15deff416769',
    'nextafter|fc04258605bf951e2 f410e5191397c7fb0|fc04258605bf951e1',
    'nextafter|f412227e15fa0bdf2 f4118dfc1816c0868|f412227e15fa0bdf1',
    'nextafter|fc1164f3d58b22a74 f7f91aa44daa1b7d5|fc1164f3d58b22a73',
    'nextafter|f3aa1fe592f7e6bf3 fc036666a4dab2a26|f3aa1fe592f7e6bf2',
    'nextafter|fc121bec8dc196600 ff528f04ef2f4cde3|fc121bec8dc196601',
    'nextafter|f32012c662aeeb7b7 f4034752200bcc81c|f32012c662aeeb7b8',
    'nextafter|fc11fbc287093eb3f f401855b68916dfc8|fc11fbc287093eb3e',
    'nextafter|fc00e2d239d8b9010 fbcda47c2f6d75c0b|fc00e2d239d8b900f',
    'nextafter|fc0400949d35238b2 f3fdb37654861fd00|fc0400949d35238b1',
    'nextafter|fda0bf3315cb49df4 f403c32554a629270|fda0bf3315cb49df3',
    'nextafter|fc03ab88741841fb8 fbb87fd1058384260|fc03ab88741841fb7',
    'nextafter|fc043d6a7a9175db9 fbd717d71cd205628|fc043d6a7a9175db8',
    'nextafter|f402b9b1a53a4b0f4 f5eab96b6630988b0|f402b9b1a53a4b0f5',
    'nextafter|fb9c9b076296c3578 fbf15a8b6c6ea3c5c|fb9c9b076296c3579',
    'nextafter|f4042ec739584ef0c fbab06045a7a98f26|f4042ec739584ef0b',
    'nextafter|f3f77785ecf716212 f41257daa208f5112|f3f77785ecf716213',
    'nextafter|f3ff3a482d92d2420 fe4d3e8f3a79c3ebe|f3ff3a482d92d241f',
    'nextafter|fc02ac896b31f0168 fc010b77b94a95d78|fc02ac896b31f0167',
    'nextafter|fc12d24e7255e928a f402bc7775d8225c4|fc12d24e7255e9289',
    'nextafter|fc0428bcde9986f26 f4032ca18f7b15e7e|fc0428bcde9986f25',
    'nextafter|faa0703e95255c2bf fc12a5d30f28beed4|faa0703e95255c2c0',
    'nextafter|fbc81341b1bcc1201 f40146dc554691448|fbc81341b1bcc1200',
    'nextafter|f41240d9032f8ad44 f3e00c6397d0f3ff3|f41240d9032f8ad43',
    'nextafter|f4041a4b40a74ee84 fc039bebf4c67338e|f4041a4b40a74ee83',
    'nextafter|fc03b219dab90572e faa27d3b881833f2a|fc03b219dab90572d',
    'nextafter|fc12458e1798acff0 f4029adcbe10588c8|fc12458e1798acfef',
    'nextafter|f40179987f6bf21f0 fc03ed703304eecbe|f40179987f6bf21ef',
    'nextafter|f01e84485fb364854 fc03a7679fe07b562|f01e84485fb364853',
    'nextafter|fc020743b5eb437dc f412da1d418341b16|fc020743b5eb437db',
    'nextafter|fc03f7e51da558123 fa33d44a5f6b604c2|fc03f7e51da558122',
    'nextafter|fc035f182cf37b1ec f4012c1ddb25df1c0|fc035f182cf37b1eb',
    'nextafter|fc0f2e35252edeb48 fc02551127c71ea2c|fc0f2e35252edeb47',
    'nextafter|f403c544de1f36310 fc1138e149272df0c|f403c544de1f3630f',
    'nextafter|f39b191800b9a32be f3dd7c1e95409d462|f39b191800b9a32bf',
    'nextafter|fc0429abae85e46c4 f4125df8902734a76|fc0429abae85e46c3',
    'nextafter|fc02f96b2399bbcfc f3b8122c3111e8362|fc02f96b2399bbcfb',
    'nextafter|f4039ee730a2fbb68 f40304b43acc3e780|f4039ee730a2fbb67',
    'nextafter|fc03ef6f7c0590709 f41272183e9947d2c|fc03ef6f7c0590708',
    'nextafter|fc11516d0546e89b0 fc03288311f71e8b8|fc11516d0546e89af',
    'nextafter|f8924b5b6e87dedbe fc027b44a7925af68|f8924b5b6e87dedbf',
    'nextafter|f411f4417993eb0e0 f4013fa54f6d0d860|f411f4417993eb0df',
    'nextafter|f37440a442d8026dd fd6d409275ccebeb8|f37440a442d8026dc',
    'nextafter|fbb55dec90d44e57d fc11c79269c00fd0a|fbb55dec90d44e57e',
    'nextafter|f3b3f1b117ecd624d fc1157ce660da4b9c|f3b3f1b117ecd624c',
    'hypot|f0000000000000000 f0000000000000000|f0000000000000000',
    'hypot|f0000000000000000 f8000000000000000|f0000000000000000',
    'hypot|f0000000000000000 f3ff0000000000000|f3ff0000000000000',
    'hypot|f0000000000000000 fbff0000000000000|f3ff0000000000000',
    'hypot|f0000000000000000 f4004000000000000|f4004000000000000',
    'hypot|f0000000000000000 fc008000000000000|f4008000000000000',
    'hypot|f0000000000000000 f3fe0000000000000|f3fe0000000000000',
    'hypot|f0000000000000000 f7ff0000000000000|f7ff0000000000000',
    'hypot|f0000000000000000 ffff0000000000000|f7ff0000000000000',
    'hypot|f0000000000000000 nan|nan',
    'hypot|f0000000000000000 f0000000000000001|f0000000000000001',
    'hypot|f0000000000000000 fffefffffffffffff|f7fefffffffffffff',
    'hypot|f8000000000000000 f0000000000000000|f0000000000000000',
    'hypot|f8000000000000000 f8000000000000000|f0000000000000000',
    'hypot|f8000000000000000 f3ff0000000000000|f3ff0000000000000',
    'hypot|f8000000000000000 fbff0000000000000|f3ff0000000000000',
    'hypot|f8000000000000000 f4004000000000000|f4004000000000000',
    'hypot|f8000000000000000 fc008000000000000|f4008000000000000',
    'hypot|f8000000000000000 f3fe0000000000000|f3fe0000000000000',
    'hypot|f8000000000000000 f7ff0000000000000|f7ff0000000000000',
    'hypot|f8000000000000000 ffff0000000000000|f7ff0000000000000',
    'hypot|f8000000000000000 nan|nan',
    'hypot|f8000000000000000 f0000000000000001|f0000000000000001',
    'hypot|f8000000000000000 fffefffffffffffff|f7fefffffffffffff',
    'hypot|f3ff0000000000000 f0000000000000000|f3ff0000000000000',
    'hypot|f3ff0000000000000 f8000000000000000|f3ff0000000000000',
    'hypot|f3ff0000000000000 f3ff0000000000000|f3ff6a09e667f3bcd',
    'hypot|f3ff0000000000000 fbff0000000000000|f3ff6a09e667f3bcd',
    'hypot|f3ff0000000000000 f4004000000000000|f40058a68a4a8d9f3',
    'hypot|f3ff0000000000000 fc008000000000000|f40094c583ada5b53',
    'hypot|f3ff0000000000000 f3fe0000000000000|f3ff1e3779b97f4a8',
    'hypot|f3ff0000000000000 f7ff0000000000000|f7ff0000000000000',
    'hypot|f3ff0000000000000 ffff0000000000000|f7ff0000000000000',
    'hypot|f3ff0000000000000 nan|nan',
    'hypot|f3ff0000000000000 f0000000000000001|f3ff0000000000000',
    'hypot|f3ff0000000000000 fffefffffffffffff|f7fefffffffffffff',
    'hypot|fbff0000000000000 f0000000000000000|f3ff0000000000000',
    'hypot|fbff0000000000000 f8000000000000000|f3ff0000000000000',
    'hypot|fbff0000000000000 f3ff0000000000000|f3ff6a09e667f3bcd',
    'hypot|fbff0000000000000 fbff0000000000000|f3ff6a09e667f3bcd',
    'hypot|fbff0000000000000 f4004000000000000|f40058a68a4a8d9f3',
    'hypot|fbff0000000000000 fc008000000000000|f40094c583ada5b53',
    'hypot|fbff0000000000000 f3fe0000000000000|f3ff1e3779b97f4a8',
    'hypot|fbff0000000000000 f7ff0000000000000|f7ff0000000000000',
    'hypot|fbff0000000000000 ffff0000000000000|f7ff0000000000000',
    'hypot|fbff0000000000000 nan|nan',
    'hypot|fbff0000000000000 f0000000000000001|f3ff0000000000000',
    'hypot|fbff0000000000000 fffefffffffffffff|f7fefffffffffffff',
    'hypot|f4004000000000000 f0000000000000000|f4004000000000000',
    'hypot|f4004000000000000 f8000000000000000|f4004000000000000',
    'hypot|f4004000000000000 f3ff0000000000000|f40058a68a4a8d9f3',
    'hypot|f4004000000000000 fbff0000000000000|f40058a68a4a8d9f3',
    'hypot|f4004000000000000 f4004000000000000|f400c48c6001f0ac0',
    'hypot|f4004000000000000 fc008000000000000|f400f3db2174e7468',
    'hypot|f4004000000000000 f3fe0000000000000|f400465655f122ff6',
    'hypot|f4004000000000000 f7ff0000000000000|f7ff0000000000000',
    'hypot|f4004000000000000 ffff0000000000000|f7ff0000000000000',
    'hypot|f4004000000000000 nan|nan',
    'hypot|f4004000000000000 f0000000000000001|f4004000000000000',
    'hypot|f4004000000000000 fffefffffffffffff|f7fefffffffffffff',
    'hypot|fc008000000000000 f0000000000000000|f4008000000000000',
    'hypot|fc008000000000000 f8000000000000000|f4008000000000000',
    'hypot|fc008000000000000 f3ff0000000000000|f40094c583ada5b53',
    'hypot|fc008000000000000 fbff0000000000000|f40094c583ada5b53',
    'hypot|fc008000000000000 f4004000000000000|f400f3db2174e7468',
    'hypot|fc008000000000000 fc008000000000000|f4010f876ccdf6cd9',
    'hypot|fc008000000000000 f3fe0000000000000|f400854bfb363dc39',
    'hypot|fc008000000000000 f7ff0000000000000|f7ff0000000000000',
    'hypot|fc008000000000000 ffff0000000000000|f7ff0000000000000',
    'hypot|fc008000000000000 nan|nan',
    'hypot|fc008000000000000 f0000000000000001|f4008000000000000',
    'hypot|fc008000000000000 fffefffffffffffff|f7fefffffffffffff',
    'hypot|f3fe0000000000000 f0000000000000000|f3fe0000000000000',
    'hypot|f3fe0000000000000 f8000000000000000|f3fe0000000000000',
    'hypot|f3fe0000000000000 f3ff0000000000000|f3ff1e3779b97f4a8',
    'hypot|f3fe0000000000000 fbff0000000000000|f3ff1e3779b97f4a8',
    'hypot|f3fe0000000000000 f4004000000000000|f400465655f122ff6',
    'hypot|f3fe0000000000000 fc008000000000000|f400854bfb363dc39',
    'hypot|f3fe0000000000000 f3fe0000000000000|f3fe6a09e667f3bcd',
    'hypot|f3fe0000000000000 f7ff0000000000000|f7ff0000000000000',
    'hypot|f3fe0000000000000 ffff0000000000000|f7ff0000000000000',
    'hypot|f3fe0000000000000 nan|nan',
    'hypot|f3fe0000000000000 f0000000000000001|f3fe0000000000000',
    'hypot|f3fe0000000000000 fffefffffffffffff|f7fefffffffffffff',
    'hypot|f7ff0000000000000 f0000000000000000|f7ff0000000000000',
    'hypot|f7ff0000000000000 f8000000000000000|f7ff0000000000000',
    'hypot|f7ff0000000000000 f3ff0000000000000|f7ff0000000000000',
    'hypot|f7ff0000000000000 fbff0000000000000|f7ff0000000000000',
    'hypot|f7ff0000000000000 f4004000000000000|f7ff0000000000000',
    'hypot|f7ff0000000000000 fc008000000000000|f7ff0000000000000',
    'hypot|f7ff0000000000000 f3fe0000000000000|f7ff0000000000000',
    'hypot|f7ff0000000000000 f7ff0000000000000|f7ff0000000000000',
    'hypot|f7ff0000000000000 ffff0000000000000|f7ff0000000000000',
    'hypot|f7ff0000000000000 nan|f7ff0000000000000',
    'hypot|f7ff0000000000000 f0000000000000001|f7ff0000000000000',
    'hypot|f7ff0000000000000 fffefffffffffffff|f7ff0000000000000',
    'hypot|ffff0000000000000 f0000000000000000|f7ff0000000000000',
    'hypot|ffff0000000000000 f8000000000000000|f7ff0000000000000',
    'hypot|ffff0000000000000 f3ff0000000000000|f7ff0000000000000',
    'hypot|ffff0000000000000 fbff0000000000000|f7ff0000000000000',
    'hypot|ffff0000000000000 f4004000000000000|f7ff0000000000000',
    'hypot|ffff0000000000000 fc008000000000000|f7ff0000000000000',
    'hypot|ffff0000000000000 f3fe0000000000000|f7ff0000000000000',
    'hypot|ffff0000000000000 f7ff0000000000000|f7ff0000000000000',
    'hypot|ffff0000000000000 ffff0000000000000|f7ff0000000000000',
    'hypot|ffff0000000000000 nan|f7ff0000000000000',
    'hypot|ffff0000000000000 f0000000000000001|f7ff0000000000000',
    'hypot|ffff0000000000000 fffefffffffffffff|f7ff0000000000000',
    'hypot|nan f0000000000000000|nan',
    'hypot|nan f8000000000000000|nan',
    'hypot|nan f3ff0000000000000|nan',
    'hypot|nan fbff0000000000000|nan',
    'hypot|nan f4004000000000000|nan',
    'hypot|nan fc008000000000000|nan',
    'hypot|nan f3fe0000000000000|nan',
    'hypot|nan f7ff0000000000000|f7ff0000000000000',
    'hypot|nan ffff0000000000000|f7ff0000000000000',
    'hypot|nan nan|nan',
    'hypot|nan f0000000000000001|nan',
    'hypot|nan fffefffffffffffff|nan',
    'hypot|f0000000000000001 f0000000000000000|f0000000000000001',
    'hypot|f0000000000000001 f8000000000000000|f0000000000000001',
    'hypot|f0000000000000001 f3ff0000000000000|f3ff0000000000000',
    'hypot|f0000000000000001 fbff0000000000000|f3ff0000000000000',
    'hypot|f0000000000000001 f4004000000000000|f4004000000000000',
    'hypot|f0000000000000001 fc008000000000000|f4008000000000000',
    'hypot|f0000000000000001 f3fe0000000000000|f3fe0000000000000',
    'hypot|f0000000000000001 f7ff0000000000000|f7ff0000000000000',
    'hypot|f0000000000000001 ffff0000000000000|f7ff0000000000000',
    'hypot|f0000000000000001 nan|nan',
    'hypot|f0000000000000001 f0000000000000001|f0000000000000001',
    'hypot|f0000000000000001 fffefffffffffffff|f7fefffffffffffff',
    'hypot|fffefffffffffffff f0000000000000000|f7fefffffffffffff',
    'hypot|fffefffffffffffff f8000000000000000|f7fefffffffffffff',
    'hypot|fffefffffffffffff f3ff0000000000000|f7fefffffffffffff',
    'hypot|fffefffffffffffff fbff0000000000000|f7fefffffffffffff',
    'hypot|fffefffffffffffff f4004000000000000|f7fefffffffffffff',
    'hypot|fffefffffffffffff fc008000000000000|f7fefffffffffffff',
    'hypot|fffefffffffffffff f3fe0000000000000|f7fefffffffffffff',
    'hypot|fffefffffffffffff f7ff0000000000000|f7ff0000000000000',
    'hypot|fffefffffffffffff ffff0000000000000|f7ff0000000000000',
    'hypot|fffefffffffffffff nan|nan',
    'hypot|fffefffffffffffff f0000000000000001|f7fefffffffffffff',
    'hypot|fffefffffffffffff fffefffffffffffff|f7ff0000000000000',
    'hypot|f40fe6faf5dd20760 fc04275b050188a5c|f40fe6faf743653df',
    'hypot|fded44e5917799606 f3ff79c95afc90480|f5ed44e5917799606',
    'hypot|fc12226c1b427fbec f4113d8850a03f1a4|f4124afc73ca8909d',
    'hypot|fc11cf81f3f600f68 fc0419e61cf729bad|f411cf81f40b6f441',
    'hypot|fbd175f9346ac6c3a f4042fefdf90084ec|f4042fefdf90084ec',
    'hypot|fc1118c221d7befb4 fbf4df421c5a0e608|f41118c221d7befb4',
    'hypot|fc04340d3e5ff2548 fc0248fc053c75760|f4043ed794c291ee4',
    'hypot|f4041b17b36549366 fc0395e0e07cb452b|f4045c518515c88a8',
    'hypot|fc02ce20d317b8980 fc031ddb13b2fc806|f4036f90ae1314789',
    'hypot|f3aa402fc3bcafedc fc041f280afa23150|f4041f280afa23150',
    'hypot|fc043a1ad73b88037 f5137a7ccb019d615|f5137a7ccb019d615',
    'hypot|fc041003712edeb54 f4124b77451e77f88|f4124b77452571c45',
    'hypot|fe0a2689db050acae f8dc4bc263054cbef|f60a2689db050acae',
    'hypot|f41121c185eb6948c fbfe1917c28279800|f41121c185eb6b6a2',
    'hypot|fc033d9b90d9e5f3f f4125c0b83a15d20c|f4125c0b83a3a0cad',
    'hypot|f0b3933e3139a2a6e f4037909f30fa0bb8|f4037909f30fa0bb8',
    'hypot|f4120a1de15e4c394 f4028df49305b0834|f4120a1de15f75c73',
    'hypot|f404173a7dce4b22c f40154ca9b07ab810|f4041a758fc9de211',
    'hypot|fc04100572df77d13 f40f121b90d7621a0|f40f121b92f348e34',
    'hypot|f4112c438aee939c0 fc03cc9d8eb0cb95d|f4112c438b04a86a0',
    'hypot|fc1025c8555e95c54 f58144afb07552c79|f58144afb07552c79',
    'hypot|f40e6035776b890a0 f3fe4070425e75ec0|f40e6035776c1ace6',
    'hypot|fbce2d696a6294ee5 f403bdee501721b0c|f403bdee501721b0c',
    'hypot|f39afef54396c1558 fc0225b0e725226d4|f40225b0e725226d4',
    'hypot|fc03c7a4715b13ece f403f3a3b006415dc|f4045219e38068617',
    'hypot|f3e2b7cec3b52d6f2 f400a1e826b77a130|f400a1e826b77a130',
    'hypot|f3ff45df6f5d1fd20 f402f8a58e01585a8|f402fa49bb849ede2',
    'hypot|f4033e451b33b5da0 fc12935b3d7a89552|f412935b3d7c7f98d',
    'hypot|f39e394957aeb4f35 fbaa0fcbed30bc4d5|f3aa0fcbede54a5cf',
    'hypot|f020973de17c502c4 f4118499856a35d88|f4118499856a35d88',
    'hypot|f4043697861d7d914 f3ade0a75d47eae90|f4043697861d7d914',
    'hypot|f4009d6eac82af5c0 fc042ce27ee261f5e|f4042dfe0368d9124',
    'hypot|fc03143d1fa700ebf f40309fea859f2364|f4037f7c444e6e441',
    'hypot|f403b83eef163f88c fc039d2e3a6d6de68|f4042de22cf58b0e6',
    'hypot|f2f7d7c0f14f870e3 fc12de1fe3f1dc05a|f412de1fe3f1dc05a',
    'hypot|fbd98b9fe3ca62783 fba6a74eb309988b1|f3d98b9fe3ca62783',
    'hypot|f4038dad95a2ebb68 f400cdd741a4b4810|f40391d8b41adb3a3',
    'hypot|fc03379c9274ce97e f6dbe201aa80c2afb|f6dbe201aa80c2afb',
    'hypot|f4124bcc30269cd90 f4020387c20ad2d70|f4124bcc302702597',
    'hypot|f412dc39659e3eea0 fc043b4b8b638a938|f412dc3965a4c4e69',
    'hypot|f38330eeb767284d4 f3bbc6f64a64b00db|f3bbc6f64a64b00db',
    'hypot|fc123eb5192d7dd06 f172381c9df304d27|f4123eb5192d7dd06',
    'hypot|f7d51d6c4462879b9 fbd36cc07e9b1504d|f7d51d6c4462879b9',
    'hypot|fc031d67f1da5e304 fc042c0451724cdd3|f4044c39ea9dd7404',
    'hypot|f3c98da7ef6ea7a5a fbad1dc5e00c2e639|f3c98da7ef6ea7a5a',
    'hypot|fbab5ce6b808d452d f7850e272439f8436|f7850e272439f8436',
    'hypot|fc1142a444098e722 f41258de16a30a484|f4127cbbc90f7697c',
    'hypot|f5c3a4a9a739655ce fc11ee0ff85b2c732|f5c3a4a9a739655ce',
    'hypot|fbf027f7dc2ed8c1f f4115dc294960afd8|f4115dc294960afd8',
    'hypot|f3a4319530988cbfa fd698a229c8b9ab97|f5698a229c8b9ab97',
    'hypot|f4039fc738f118480 fc0102b79592a68a0|f403a4c769cb8334a',
    'hypot|fc12263ff47ec4be4 f3c98cf5b01aab8ab|f412263ff47ec4be4',
    'hypot|f67136c936bf4247d fbda09f1c2f514f2e|f67136c936bf4247d',
    'hypot|fc042c10ab14889f9 fdb158da3f80240d0|f5b158da3f80240d0',
    'hypot|f402362336d3b8a10 fc1257c54553dd5d0|f41257c545546942c',
    'hypot|f3bc1e061f041a97a f8bb7be9c9cdf43ed|f3bc1e061f041a97a',
    'hypot|fc11c6e5fb7b86ef2 fc01edd9b654f1a70|f411c6e5fb7c9300c',
    'hypot|fc111adc904fe6e60 fc017a525b4579500|f4111adc9050e3e5b',
    'hypot|f3d2d5541907581b5 fc0179de757721050|f40179de757721050',
    'hypot|fc1216b434ec107a2 f403fe2d7a8911f8c|f41216b434f35c464',
    'log|f0000000000000000 f0000000000000000|!ValueError:math domain er' +
    'ror',
    'log|f0000000000000000 f8000000000000000|!ValueError:math domain er' +
    'ror',
    'log|f0000000000000000 f3ff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f0000000000000000 fbff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f0000000000000000 f4004000000000000|!ValueError:math domain er' +
    'ror',
    'log|f0000000000000000 fc008000000000000|!ValueError:math domain er' +
    'ror',
    'log|f0000000000000000 f3fe0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f0000000000000000 f7ff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f0000000000000000 ffff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f0000000000000000 nan|!ValueError:math domain error',
    'log|f0000000000000000 f0000000000000001|!ValueError:math domain er' +
    'ror',
    'log|f0000000000000000 fffefffffffffffff|!ValueError:math domain er' +
    'ror',
    'log|f8000000000000000 f0000000000000000|!ValueError:math domain er' +
    'ror',
    'log|f8000000000000000 f8000000000000000|!ValueError:math domain er' +
    'ror',
    'log|f8000000000000000 f3ff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f8000000000000000 fbff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f8000000000000000 f4004000000000000|!ValueError:math domain er' +
    'ror',
    'log|f8000000000000000 fc008000000000000|!ValueError:math domain er' +
    'ror',
    'log|f8000000000000000 f3fe0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f8000000000000000 f7ff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f8000000000000000 ffff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f8000000000000000 nan|!ValueError:math domain error',
    'log|f8000000000000000 f0000000000000001|!ValueError:math domain er' +
    'ror',
    'log|f8000000000000000 fffefffffffffffff|!ValueError:math domain er' +
    'ror',
    'log|f3ff0000000000000 f0000000000000000|!ValueError:math domain er' +
    'ror',
    'log|f3ff0000000000000 f8000000000000000|!ValueError:math domain er' +
    'ror',
    'log|f3ff0000000000000 f3ff0000000000000|!ZeroDivisionError:float d' +
    'ivision by zero',
    'log|f3ff0000000000000 fbff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f3ff0000000000000 f4004000000000000|f0000000000000000',
    'log|f3ff0000000000000 fc008000000000000|!ValueError:math domain er' +
    'ror',
    'log|f3ff0000000000000 f3fe0000000000000|f8000000000000000',
    'log|f3ff0000000000000 f7ff0000000000000|f0000000000000000',
    'log|f3ff0000000000000 ffff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f3ff0000000000000 nan|nan',
    'log|f3ff0000000000000 f0000000000000001|f8000000000000000',
    'log|f3ff0000000000000 fffefffffffffffff|!ValueError:math domain er' +
    'ror',
    'log|fbff0000000000000 f0000000000000000|!ValueError:math domain er' +
    'ror',
    'log|fbff0000000000000 f8000000000000000|!ValueError:math domain er' +
    'ror',
    'log|fbff0000000000000 f3ff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|fbff0000000000000 fbff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|fbff0000000000000 f4004000000000000|!ValueError:math domain er' +
    'ror',
    'log|fbff0000000000000 fc008000000000000|!ValueError:math domain er' +
    'ror',
    'log|fbff0000000000000 f3fe0000000000000|!ValueError:math domain er' +
    'ror',
    'log|fbff0000000000000 f7ff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|fbff0000000000000 ffff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|fbff0000000000000 nan|!ValueError:math domain error',
    'log|fbff0000000000000 f0000000000000001|!ValueError:math domain er' +
    'ror',
    'log|fbff0000000000000 fffefffffffffffff|!ValueError:math domain er' +
    'ror',
    'log|f4004000000000000 f0000000000000000|!ValueError:math domain er' +
    'ror',
    'log|f4004000000000000 f8000000000000000|!ValueError:math domain er' +
    'ror',
    'log|f4004000000000000 f3ff0000000000000|!ZeroDivisionError:float d' +
    'ivision by zero',
    'log|f4004000000000000 fbff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f4004000000000000 f4004000000000000|f3ff0000000000000',
    'log|f4004000000000000 fc008000000000000|!ValueError:math domain er' +
    'ror',
    'log|f4004000000000000 f3fe0000000000000|fbff5269e12f346e3',
    'log|f4004000000000000 f7ff0000000000000|f0000000000000000',
    'log|f4004000000000000 ffff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f4004000000000000 nan|nan',
    'log|f4004000000000000 f0000000000000001|fbf542a8a51f2ea71',
    'log|f4004000000000000 fffefffffffffffff|!ValueError:math domain er' +
    'ror',
    'log|fc008000000000000 f0000000000000000|!ValueError:math domain er' +
    'ror',
    'log|fc008000000000000 f8000000000000000|!ValueError:math domain er' +
    'ror',
    'log|fc008000000000000 f3ff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|fc008000000000000 fbff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|fc008000000000000 f4004000000000000|!ValueError:math domain er' +
    'ror',
    'log|fc008000000000000 fc008000000000000|!ValueError:math domain er' +
    'ror',
    'log|fc008000000000000 f3fe0000000000000|!ValueError:math domain er' +
    'ror',
    'log|fc008000000000000 f7ff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|fc008000000000000 ffff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|fc008000000000000 nan|!ValueError:math domain error',
    'log|fc008000000000000 f0000000000000001|!ValueError:math domain er' +
    'ror',
    'log|fc008000000000000 fffefffffffffffff|!ValueError:math domain er' +
    'ror',
    'log|f3fe0000000000000 f0000000000000000|!ValueError:math domain er' +
    'ror',
    'log|f3fe0000000000000 f8000000000000000|!ValueError:math domain er' +
    'ror',
    'log|f3fe0000000000000 f3ff0000000000000|!ZeroDivisionError:float d' +
    'ivision by zero',
    'log|f3fe0000000000000 fbff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f3fe0000000000000 f4004000000000000|fbfe835023ee21dd5',
    'log|f3fe0000000000000 fc008000000000000|!ValueError:math domain er' +
    'ror',
    'log|f3fe0000000000000 f3fe0000000000000|f3ff0000000000000',
    'log|f3fe0000000000000 f7ff0000000000000|f8000000000000000',
    'log|f3fe0000000000000 ffff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f3fe0000000000000 nan|nan',
    'log|f3fe0000000000000 f0000000000000001|f3f4e829f39aef509',
    'log|f3fe0000000000000 fffefffffffffffff|!ValueError:math domain er' +
    'ror',
    'log|f7ff0000000000000 f0000000000000000|!ValueError:math domain er' +
    'ror',
    'log|f7ff0000000000000 f8000000000000000|!ValueError:math domain er' +
    'ror',
    'log|f7ff0000000000000 f3ff0000000000000|!ZeroDivisionError:float d' +
    'ivision by zero',
    'log|f7ff0000000000000 fbff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f7ff0000000000000 f4004000000000000|f7ff0000000000000',
    'log|f7ff0000000000000 fc008000000000000|!ValueError:math domain er' +
    'ror',
    'log|f7ff0000000000000 f3fe0000000000000|ffff0000000000000',
    'log|f7ff0000000000000 f7ff0000000000000|nan',
    'log|f7ff0000000000000 ffff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f7ff0000000000000 nan|nan',
    'log|f7ff0000000000000 f0000000000000001|ffff0000000000000',
    'log|f7ff0000000000000 fffefffffffffffff|!ValueError:math domain er' +
    'ror',
    'log|ffff0000000000000 f0000000000000000|!ValueError:math domain er' +
    'ror',
    'log|ffff0000000000000 f8000000000000000|!ValueError:math domain er' +
    'ror',
    'log|ffff0000000000000 f3ff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|ffff0000000000000 fbff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|ffff0000000000000 f4004000000000000|!ValueError:math domain er' +
    'ror',
    'log|ffff0000000000000 fc008000000000000|!ValueError:math domain er' +
    'ror',
    'log|ffff0000000000000 f3fe0000000000000|!ValueError:math domain er' +
    'ror',
    'log|ffff0000000000000 f7ff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|ffff0000000000000 ffff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|ffff0000000000000 nan|!ValueError:math domain error',
    'log|ffff0000000000000 f0000000000000001|!ValueError:math domain er' +
    'ror',
    'log|ffff0000000000000 fffefffffffffffff|!ValueError:math domain er' +
    'ror',
    'log|nan f0000000000000000|!ValueError:math domain error',
    'log|nan f8000000000000000|!ValueError:math domain error',
    'log|nan f3ff0000000000000|!ZeroDivisionError:float division by zer' +
    'o',
    'log|nan fbff0000000000000|!ValueError:math domain error',
    'log|nan f4004000000000000|nan',
    'log|nan fc008000000000000|!ValueError:math domain error',
    'log|nan f3fe0000000000000|nan',
    'log|nan f7ff0000000000000|nan',
    'log|nan ffff0000000000000|!ValueError:math domain error',
    'log|nan nan|nan',
    'log|nan f0000000000000001|nan',
    'log|nan fffefffffffffffff|!ValueError:math domain error',
    'log|f0000000000000001 f0000000000000000|!ValueError:math domain er' +
    'ror',
    'log|f0000000000000001 f8000000000000000|!ValueError:math domain er' +
    'ror',
    'log|f0000000000000001 f3ff0000000000000|!ZeroDivisionError:float d' +
    'ivision by zero',
    'log|f0000000000000001 fbff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f0000000000000001 f4004000000000000|fc0896398daf4284a',
    'log|f0000000000000001 fc008000000000000|!ValueError:math domain er' +
    'ror',
    'log|f0000000000000001 f3fe0000000000000|f4090c80000000000',
    'log|f0000000000000001 f7ff0000000000000|f8000000000000000',
    'log|f0000000000000001 ffff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|f0000000000000001 nan|nan',
    'log|f0000000000000001 f0000000000000001|f3ff0000000000000',
    'log|f0000000000000001 fffefffffffffffff|!ValueError:math domain er' +
    'ror',
    'log|fffefffffffffffff f0000000000000000|!ValueError:math domain er' +
    'ror',
    'log|fffefffffffffffff f8000000000000000|!ValueError:math domain er' +
    'ror',
    'log|fffefffffffffffff f3ff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|fffefffffffffffff fbff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|fffefffffffffffff f4004000000000000|!ValueError:math domain er' +
    'ror',
    'log|fffefffffffffffff fc008000000000000|!ValueError:math domain er' +
    'ror',
    'log|fffefffffffffffff f3fe0000000000000|!ValueError:math domain er' +
    'ror',
    'log|fffefffffffffffff f7ff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|fffefffffffffffff ffff0000000000000|!ValueError:math domain er' +
    'ror',
    'log|fffefffffffffffff nan|!ValueError:math domain error',
    'log|fffefffffffffffff f0000000000000001|!ValueError:math domain er' +
    'ror',
    'log|fffefffffffffffff fffefffffffffffff|!ValueError:math domain er' +
    'ror',
    'log|f4036e050a6a44704 f3a176fbce579f156|fbfa8bdd434459aa3',
    'log|fbfa1ff4fb523f3e7 f826f1e6a6ed17578|!ValueError:math domain er' +
    'ror',
    'log|f41167d16bc31ee3c f3bc5c9e4beb9836c|fbfd1c809a67a3d50',
    'log|fc0057524dcc113a0 fc112d9c42066d742|!ValueError:math domain er' +
    'ror',
    'log|f4128bfc5cb13cb5c fc10b36d27f2bb964|!ValueError:math domain er' +
    'ror',
    'log|f7fa320de5460c295 fc10cd25f2002c6d4|!ValueError:math domain er' +
    'ror',
    'log|f404089d45ca0f458 f4036dba123a3e88a|f3ff1e3b0b555de2a',
    'log|fcaf407c939c4cd4b fbf4b89b090f4f154|!ValueError:math domain er' +
    'ror',
    'log|f403734738f28a252 fc121d0124c7f2650|!ValueError:math domain er' +
    'ror',
    'log|fc12772a155d5bc87 f4031cfc034fec034|!ValueError:math domain er' +
    'ror',
    'log|fc11959714c013d0e f82c5c1f68ca2f74e|!ValueError:math domain er' +
    'ror',
    'log|fc03fb766d6344ed0 f3edd2c438478984d|!ValueError:math domain er' +
    'ror',
    'log|f4033c0d330e51914 fc1293daace133718|!ValueError:math domain er' +
    'ror',
    'log|fc03b675bcd8b4cae fbf71effccd830003|!ValueError:math domain er' +
    'ror',
    'log|fc11290a6ac56eab6 f40f03654be4e80b0|!ValueError:math domain er' +
    'ror',
    'log|f3e40187291803ab6 fc043204395a3eb8e|!ValueError:math domain er' +
    'ror',
    'log|fba3fd4e208cdf584 fee2351b503cea117|!ValueError:math domain er' +
    'ror',
    'log|f3df3e164f9c1ae72 f88366cfcd4a0568a|!ValueError:math domain er' +
    'ror',
    'log|fa697f009972651dd f4122c513793280e4|!ValueError:math domain er' +
    'ror',
    'log|fc02656e419d129e0 fc1250935c27ef060|!ValueError:math domain er' +
    'ror',
    'log|f9026f0aba17cf9a9 f4038671f5def4b84|!ValueError:math domain er' +
    'ror',
    'log|fbb27eaf8268c8f3b fad45066ea4f40ee3|!ValueError:math domain er' +
    'ror',
    'log|fc11710368c55cf02 f5fb123f53f262b2b|!ValueError:math domain er' +
    'ror',
    'log|fc105f66ca64bb500 f4041b724cdb788aa|!ValueError:math domain er' +
    'ror',
    'log|fc04119d5632aad97 f40d72bd4973b27a0|!ValueError:math domain er' +
    'ror',
    'log|f402204f15e22b448 f3b1e20e04f43e648|fbfa5107f43a0b735',
    'log|f98e26cca513022bb f3f932185071242da|!ValueError:math domain er' +
    'ror',
    'log|fb9aef2163d18e424 fc129d41f36a69a02|!ValueError:math domain er' +
    'ror',
    'log|fc02e5a6b2813386c f10a30021a2152102|!ValueError:math domain er' +
    'ror',
    'log|f80c7036f4c72d03a f3ff27ff66b9fb6e0|!ValueError:math domain er' +
    'ror',
    'log|fc1269c56e04fcdec f2ae52e26f8d3f4e2|!ValueError:math domain er' +
    'ror',
    'log|fc005c65bfbb99e00 fea7637e8173e11c6|!ValueError:math domain er' +
    'ror',
    'log|fc00ffcd7ffa325d0 fc11f9beb637df162|!ValueError:math domain er' +
    'ror',
    'log|f41261dc7678ee896 fc10cc00ffaf3167c|!ValueError:math domain er' +
    'ror',
    'log|f403dd64f865f9524 f4c83cf3f74fb6bec|f3f98eb8a6e1d3dae',
    'log|f403742f374010376 f404321cf7932ad14|f3feba142b8173c44',
    'log|fc10253745452efe8 f4128bfd4b4f560dc|!ValueError:math domain er' +
    'ror',
    'log|f4115006c4048a830 f403ebd0417bc1d4c|f400dc60123d022cb',
    'log|fc10f9bddcc83b434 fc03b1cfd1644fa54|!ValueError:math domain er' +
    'ror',
    'log|fc0384ebbc93b9b90 f403cf61faf2d91dc|!ValueError:math domain er' +
    'ror',
    'log|f403aa7d10dc54624 f403cd1e1b6e925cc|f3fef41b955bd8763',
    'log|fc1067dc3a90199e8 fbd5b31b3ed407334|!ValueError:math domain er' +
    'ror',
    'log|f410931c67672ca80 f8fd17cbcd32a78dc|!ValueError:math domain er' +
    'ror',
    'log|f404086ef14feb912 f403b550a247c40dc|f3ff0eb5b9c88937f',
    'log|f81978d6968f9e310 f4018c271d9eee528|!ValueError:math domain er' +
    'ror',
    'log|f4032ea2a76615ffe f8f2bd334d2d5a8d8|!ValueError:math domain er' +
    'ror',
    'log|fbd982d7eed029572 fc037bdcf816eab0b|!ValueError:math domain er' +
    'ror',
    'log|fe2933a82c8a589fe f41205f4a780bf280|!ValueError:math domain er' +
    'ror',
    'log|f40000ea22b020e30 f4118f9bf017412e8|f3fab9b02ce152bf1',
    'log|f403d82e420227f48 fb2a7a92ee1b61a8c|!ValueError:math domain er' +
    'ror',
    'log|f3da4740aa815007f fc120dcb1d83af6f2|!ValueError:math domain er' +
    'ror',
    'log|f47804db859e623f8 f412bd6a8ee99e06e|f4018737e3c9c2768',
    'log|fc04126ceb3d99d76 f0591f05a62b4b125|!ValueError:math domain er' +
    'ror',
    'log|f403e80499624d528 fc042c30494983037|!ValueError:math domain er' +
    'ror',
    'log|fc0326871317fc41c f4035f686378ef60e|!ValueError:math domain er' +
    'ror',
    'log|f403eb82b1e616e90 f3ff87c304955e0c0|f4020195ea1900660',
    'log|fc0f6310ae363a620 f40238dcb0e14eb60|!ValueError:math domain er' +
    'ror',
    'log|f40408c3498d3c1b2 f39a74ff42cf400ef|fbfa9bb247e1b8955',
    'log|f3f1029f294d91c23 f40248f4bff730118|fc010a3f779ce9b10',
    'log|f37d5a538124e9c74 fbf4c7d3c9f3540f2|!ValueError:math domain er' +
    'ror',
    'pow|f401458f71b6a0460 fc02c1bc4433beec4|f3de032d57ea527c9',
    'pow|f1bb698a9ce6aa6f6 f3fe7ac135072f649|f2523d705862b8146',
    'log|f1bb698a9ce6aa6f6 f4001d708085e2b4b|fc07f4d928953c49c',
    'pow|f40144ff7d8e8e6d3 f4041ffa6ae734864|f4534efbad9ef7e69',
    'pow|f1e21b93cb96dade0 f3fcd1676f8a1f7f7|f38410eb9a310a500',
    'log|f1e21b93cb96dade0 f402d6b512405996e|fc0616e2624e36aac',
    'pow|f40254f6146a8ae61 f4041019c40e57b5e|f4731282cc7e167cd',
    'pow|f2bd4c53a3204f2f4 f400771de6f701144|f0505db700d236233',
    'log|f2bd4c53a3204f2f4 f4022dab20e1a0226|fc058d74c86ec851b',
    'pow|f4000be7e077befc7 f4023592f009aa3c8|f4093d10ccc4114d5',
    'pow|f13e08775cce25c0f fbfc9c8f420fc1e45|f48d01aa39512de36',
    'log|f13e08775cce25c0f f400dc21a8555f0e4|fc0773f6e69a53481',
    'pow|f401df83c6b92dcd0 f40375f564357961c|f442e003aac56030e',
    'pow|f36aa9d866d4d16fc fbfdc257dd04e7fb0|f44027344df8946a9',
    'log|f36aa9d866d4d16fc f4022ddf226cc0b41|fc046e5691af48dc5',
    'pow|f402271e018b990cc fc031e49d10ae3940|f3c591c94c0fb7579',
    'pow|f2013dc96695fe346 f3ff20cb8d3386515|f1c0032f5cfb6ef9d',
    'log|f2013dc96695fe346 f4009795c9c835e83|fc0731070d8e1f5a6',
    'pow|f4033d2299f4bf8bc fc01549b51ca599c0|f3e80c52fac9116f7',
    'pow|f4d7321cb3c15408f f3fdecd22cdc5ea5b|f4670e53763e3715c',
    'log|f4d7321cb3c15408f f40165397ca956a0a|f4055cb4d88febd26',
    'pow|f40210f6cfd91373a f4038abde819beea8|f44b3ab48895541aa',
    'pow|f344208e34f73aba6 f3ff00847f1290fe5|f343bc2d3b26d82f8',
    'log|f344208e34f73aba6 f4033a0fb796754f4|fc045bff88bb649eb',
    'pow|f402317dfe2bbd682 fc033b55e1e80c32a|f3becd2776cf1607b',
    'pow|f7f60379ced145f20 fbfd7c13bef6618d8|f28631bdc41471142',
    'log|f7f60379ced145f20 f4018f35e70900b5a|f4078054a28135752',
    'pow|f4033ed045e85df82 fc0455d6f12a093e5|f34677a3a5e20e966',
    'pow|f4fb71bab283bf266 f3fef31befd8dce7f|f4f52076c86432186',
    'log|f4fb71bab283bf266 f3fe877ee71ded8f8|fc08462476bdfb1e7',
    'pow|f402f64064f6fdaa6 f40346c6962be866c|f45017a81bcdd26d3',
    'pow|f77b34807fca7debe fbfefb8091ca7ccb7|f08a7bd3926adfd0a',
    'log|f77b34807fca7debe f4031bdc75c8f8d4b|f406ae1bc93cab9a4',
    'pow|f4010684e4ccabbc8 fc04174a18f0870cb|f3b7e167bd434e5a7',
    'pow|f5ca5ccdd4a8a14fa fbff5ad1edeb44bb9|f19078de53a9722da',
    'log|f5ca5ccdd4a8a14fa f40002834d6c2e9d8|f407c50fbfbe6b8cb',
    'pow|f403096f26afd1c2c fc01313b46cd8e170|f3eb9873d21efb9db',
    'pow|f42d7dfe5346310e0 fc0333ca0d08fbb73|f07eff732f2ba60ae',
    'log|f42d7dfe5346310e0 f4028f45d5b58c76c|f4029955506e808ee',
    'pow|f402b776fd4d548f6 fc0338661ed8ca447|f3b526c79bfb51683',
    'pow|f4992ee854fd6627b f400f4107784ec01c|f65980dc2aa30b917',
    'log|f4992ee854fd6627b f400de4c647efd543|f405446b783cae8e7',
    'pow|f402dbd78c057b687 fc03c8d1e12d35096|f38fc161da29d1e5c',
    'pow|f1fac50734b46c147 f3ff3829e3a5cfe32|f1897ea83eaa02a5b',
    'log|f1fac50734b46c147 f3ff296d183f06f92|fc0a2a2d9713d0db3',
    'pow|f4012da20ab366826 fc0003cb551e3bd40|f3fa603c70385446f',
    'pow|f6233d1ef28483160 fbfcf90e37988c5da|f377b832ed060aa53',
    'log|f6233d1ef28483160 f40246d18a9ee0982|f406471e9890adb5c',
    'pow|f4018cb7dcaf61aef f4026a2d4c0026e14|f41cba405f3eba151',
    'pow|f34c6033e023d26c0 f400ced6259889845|f17955a3c8aebe85e',
    'log|f34c6033e023d26c0 f402dc488d514793c|fc046ea44e2bea046',
    'pow|f3ff5890de5154e24 f404362ece12dd96a|f40f8949e107ea217',
    'pow|f05339254ca4a4fa4 f3fe67dde7ac29529|f16a6ce4d1ea996f3',
    'log|f05339254ca4a4fa4 f40285a41899e4ef7|fc0704988de8dd179',
    'pow|f40221bb120908fce fc020ae9134099810|f3e466f7ba792cb01',
    'pow|f3e263e9f68fe4536 f40268de82b37ae4b|f2bd404d81b0b7396',
    'log|f3e263e9f68fe4536 f400920cc5e3743ad|fc0314656b2f4fa02',
    'pow|f402d041ccbfb5aae fc023683c23ee2c88|f3d9785e8cc7bbe4f',
    'pow|f6881796784c0341f fbff777f63013f545|f046d35bfa58ebcab',
    'log|f6881796784c0341f f402f632ed59decb1|f40646d7917c1f09f',
    'pow|f40189a19c0564c80 fc043c6cbca7d009a|f39744beb29924580',
    'pow|f1e6145188d4f1fc4 f3fdf7eade934b83e|f2f6bb828d832fd7d',
    'log|f1e6145188d4f1fc4 f4016dd38f8126090|fc06aaf2916f798d0',
    'pow|f3fe871b331608128 fc00cdb9c8ae61030|f4005231d2d8b1e12',
    'pow|f38972f19e8324f19 fc0197c2efcbc0881|f6eb5214647906562',
    'log|f38972f19e8324f19 f3ff78d7b9506238a|fc06a5288477a4ff2',
    'pow|f40304d65a88d1bc7 fc02c7b975a383980|f3c591a927a3e68e2',
    'pow|f3bb115ff3a91385d fc016611381b389ef|f57ae32f928d965a8',
    'log|f3bb115ff3a91385d f40325b1d1aabd80f|fc0302cc9ed21eb08',
    'pow|f402ca6e243b97d81 fc036acc095b4d5cb|f3a7e30ef7f62704a',
    'pow|f18556a3b94dcdca0 fbf7f1a475ddcc9b8|f403c124f4057a6dc',
    'log|f18556a3b94dcdca0 f402bbd3ec90be4fa|fc064e00bc2ef38e8',
    'pow|f401e48125437a79f fc039d32dfd99bb84|f3b37f271523da7cc',
    'pow|f1d46e9c6022c32d6 fbff0c9c0e2304560|f644bbbd9df7f3b3c',
    'log|f1d46e9c6022c32d6 f40263398be26965c|fc063f590f28aa7ef',
    'pow|f402fc8306ae12445 f3fe40d7a47bed540|f4016a23a39391764',
    'pow|f0d0a4db7cfbfc18b fbfb73ecbfa9b9a38|f448ea9f5e0e12385',
    'log|f0d0a4db7cfbfc18b f4031ff95b6d6baad|fc06869000f751909',
    'pow|f4026a6f62860cd77 fc04478429cc60ec2|f36f90df31d207a4d',
    'pow|f64ab00b18dacd6a3 f3fd3dd18ab3640e3|f4b556d2f0ec82a97',
    'log|f64ab00b18dacd6a3 f40321cbef9ac5e0f|f406194bf6a12ce74',
    'pow|f4028a46ab7905c30 fc036d179b572cc26|f3ac415a1c41873cf',
    'pow|f1e50e97e374d6594 f3ff8ef00d309db2e|f0b8a93d02046da29',
    'log|f1e50e97e374d6594 f3ff8ed9a9d210168|fc08a471e42e83e72',
    'pow|f401eaad57544daef f404774ff6e1533a4|f488d1a04f3ffd34d',
    'pow|f7677f4d85bda6603 f3fec5572253a2a53|f70386f9d1ce524bf',
    'log|f7677f4d85bda6603 f4021288cb039a73e|f4071966d3843cf15',
    'pow|f4026b1ece24c724a fc020428504ae3b7c|f3e26ca10a17a0cd4',
    'pow|f69f35a779289b986 fbfd95efb1501248c|f2f468e7fbd99a039',
    'log|f69f35a779289b986 f4009eeef746f80e9|f4078c375e970e611',
    'pow|f40240d95dfa51549 f402e4968a7f5ea60|f431494397073ca38',
    'pow|f14e6319d93d62166 f3fd242f1b9d5352d|f33a73c2d4e3e2e19',
    'log|f14e6319d93d62166 f402e59b4fdaded34|fc065ef6a518bb0e4',
    'pow|f401ba817ab42b1e6 fc0440c2630a33595|f38f1caa9ff8f3b93',
    'pow|f2c072611e535abd3 fbfd8b74f64c7864a|f479fbdda109cd854',
    'log|f2c072611e535abd3 f402e04dd83ab7664|fc0545fb0bb1aae1b',
    'pow|f4023c253412d06f8 fc03700a1f7d01664|f3b2fc544a14faa07',
    'pow|f2c548230cede335e fbffca86d15eed1df|f630b49269149fab9',
    'log|f2c548230cede335e f4030fb0284f60479|fc05330e0fefb2f5e',
    'pow|f402290cc390d985c f40435a5229aa8d00|f47b56e5689589fad',
    'pow|f34238c72928c2408 f4006be9b8a501741|f1e6656597ccf6680',
    'log|f34238c72928c2408 f402db6051088ab89|fc0483cd8bccc75c5',
    'pow|f4033ff5d81c5dde1 f403d381f3c2f83a4|f47d36709be610c84',
    'pow|f36d31ce24c08709c fbff169cfc45decaa|f49d88c0e858e3230',
    'log|f36d31ce24c08709c f403227139f7233de|fc0416cb5e4814325',
    'pow|f40024280065553d1 fc02f235551601644|f3ec61044990e2a13',
    'pow|f62259b3072f366f6 fbfd760dbc9a01715|f33705590cdf8dbec',
    'log|f62259b3072f366f6 f402fcd3b469fc186|f4061254efd25aac8',
    'pow|f4028612c0390be10 f403fbba6f16fe66c|f47165123e4d0b9dd',
    'pow|f1263616ee46d6fa0 fbfdc6c590781f88c|f5428db621e2a98e5',
    'log|f1263616ee46d6fa0 f4005707a9458990b|fc0800329164730a1',
    'pow|f403164a4fb799d8b f4048206b51441dfe|f4c5c5873301df21d',
    'pow|f66c53dbf0cd91e76 fbff0d48a1d704d0c|f1714584d15d984a0',
    'log|f66c53dbf0cd91e76 f401d22de2bb78e7c|f406b1d51b73ce5d8',
    'pow|f40317bc6c6e756bc f3ff7839fb17f5d20|f4050c15574dbc6c5',
    'pow|f09f81ea891163f7d f3fe1d14c5af02053|f21e318d926183b4b',
    'log|f09f81ea891163f7d f40274c08786bf48e|fc06e7840007af4d1',
    'pow|f4033b3cff9c9608a fc018e0de8c86c6d8|f3e43140f8cfa4c2e',
    'pow|f13832c8811dcc836 fbfd0e73116ffc30e|f4baa3e20df7d7ca7',
    'log|f13832c8811dcc836 f4026827291a45946|fc0697033d321998d',
    'pow|f4030f7a35e7930f7 f40179b1e2fb46f98|f41713768eb1f486f',
    'pow|f174103ed5a54e2a6 fbff851415fa0367c|f7dc36b7a2bb418d6',
    'log|f174103ed5a54e2a6 f3fa0c192af0bd600|f40607e15e75a3be4',
    'pow|f4011621d9b3ac5d6 f4048616f4c550a54|f466478d59dc72787',
    'pow|f35f2caec9db6b040 f4001d270a5e761a9|f29b0ded8ec2f9709',
    'log|f35f2caec9db6b040 f4001b1643dc5c673|fc06170bbaf8f211e',
    'pow|f4032499f2b78670f fc02fbadfdaae7750|f3bc656607c243f5e',
    'pow|f3eca722dbc0d1ab1 fc03012b55cb10b20|f524aa58e4fd9cd92',
    'log|f3eca722dbc0d1ab1 f402af28c419505bb|fc0137b896ffc0c0e',
    'pow|f40314214bf796a0d fc03ae33308efc36a|f3906d839c3f44d96',
    'pow|f0374eaeb3b500a36 fbfcbf1fedea868ef|f4d230d59088cbbea',
    'log|f0374eaeb3b500a36 f4013bd3bafff0a88|fc07a427b2775b4dc',
    'pow|f4022e87053632410 fc02f0ea1398e86e4|f3cc9830fbd0bf798',
    'pow|f78b18dc11621ef3f fbfe94491220162a9|f131e434a750ae229',
    'log|f78b18dc11621ef3f f401b54be1ae6f740|f407478de652726d9',
    'pow|f402ef05de50d14f2 f4025703af765b0ec|f429477e964862c4c',
    'pow|f5516ec605c40efa4 f40065e7eeb8945d6|f7b175c3669b07e6e',
    'log|f5516ec605c40efa4 f3fef300ba013f538|fc0c1d2c3e0abdc5f',
    'pow|f401ee60ab240a409 fc0353b59a5eec600|f3c04c87d3b103c82',
    'pow|f7c2011501158d4ad fbfe7696fc6ee1fbe|f13e5c74a1f84e655',
    'log|f7c2011501158d4ad f3fcf3b50ea9b0f60|fc07d93522b8fbae9',
    'pow|f400e9d9f9578eafb fc007c0000b4c1500|f3f930d6d42ba2d21',
    'pow|f2db04e3e4b8ea781 f3ffb793be8095e75|f20992e1fb01d5314',
    'log|f2db04e3e4b8ea781 f40255e07c061482c|fc0555c14a2847d1e',
    'pow|f400edc74018c37b2 fc030b13e6ee34260|f3de6707e414ce16f',
    'pow|f5d7712b4756e05b2 fbff7f5748d5ce4a4|f13b578621b3883fb',
    'log|f5d7712b4756e05b2 f40060ed87dce07ff|f40742ef61afd306a',
    'pow|f4009cb7fb8cc2898 f401d91a339ecc5f0|f40b666ff539d7cd0',
    'pow|f2d921af94fb53fdc fc00a1e4ebea7c54f|f7be345fa44bc744f',
    'log|f2d921af94fb53fdc f402e6440616e50da|fc052b63e6462b542',
    'pow|f4022546a2b5b4339 f403956f055c4e7f8|f44ffbdc1059b8f0e',
    'pow|f290bce82c4dc83f6 fbff5eb2eab4d0925|f5f49696a0de70d5b',
    'log|f290bce82c4dc83f6 f4020fd20c5bf3dbc|fc05da95ad34c9201',
    'pow|f4001cbb8967844cb fc011420364d4da38|f3fa04308fe9ae1b9',
    'pow|f092fdb298ff41f3a f3fe37ec58d5b1da7|f1e93e7122f76fc96',
    'log|f092fdb298ff41f3a f3ff3f5a9942c276a|fc0a573fe1dae3215',
    'pow|f4024f4049939cd3d fc04818d17d6f1ab6|f35b963b1c3475636',
    'pow|f40a6ec762160adaf f400c8f036f016bcd|f428163698d77bf1f',
    'log|f40a6ec762160adaf f401fcee663018832|f400ece46ff2bcd36',
    'pow|f403073331ecc374b fc02ec2bc76ccc1c8|f3c0d1ac06d0b96ad',
    'pow|f764219738bdd1957 f3f9a5f9518d1f12e|f4154e8179a836b42',
    'log|f764219738bdd1957 f401dc874d03735c7|f4072c164b7cabae9',
    'pow|f400731aa02298485 fc02db6affe0286a0|f3e822f6b3c792401',
    'pow|f27f092c2dd12a7c4 f4003acd674b60868|f04ea50bd6b711303',
    'log|f27f092c2dd12a7c4 f40319651411760d4|fc0573489aa649d6a',
    'pow|f403323bb6221a4ab fc029dc26cffdb4f0|f3c7ea67cf65291f8',
    'pow|f73a4e4016578eea0 fbfebf270fff1c1ca|f12c539b30cdb9650',
    'log|f73a4e4016578eea0 f402df9934d17c382|f406a7aeb749a73c2',
    'pow|f40269e4b1447774c fc031c1fac0eae436|f3c0d013f50aebcf7',
    'pow|f6c6f0da0a56e0ece fbfce72623a331907|f35591af2f73f2543',
    'log|f6c6f0da0a56e0ece f40323d157b149dab|f40653ec65dbd4365',
    'pow|f40321c0705a425c8 fc0125aeebe208968|f3ebc57b1a91e7683',
    'pow|f4c2179e7047259cc f3fc0c83f7a7f593f|f4187f9274fa42fa2',
    'log|f4c2179e7047259cc f3ff296cdab93f19e|f408c2e242f55baf5',
    'pow|f401f46bbd4beb5a6 f4018e9e881469b88|f41164fcb33e5321f',
    'pow|f53827bfca8b41a06 f3fc85cb2c73f36eb|f43a876c743d7216b',
    'log|f53827bfca8b41a06 f401e5e4e1b4de5cd|f405ac6478ca83ebe',
    'pow|f3ff5842b4c060ae8 fc024688e2301f9f8|f3fa8eb316a30c345',
    'pow|f38f553e3b856d4f0 fbfd66220ce35bb79|f426049d716252b5a',
    'log|f38f553e3b856d4f0 f4030411945d8d1fb|fc03bbd13a6fd1353',
    'pow|f3fa734280cd5e600 f402d4f58296123a0|f3bd7fd9675186223',
    'pow|f6a65ed5d6f4472f7 f3fd799e90bd8070f|f4f979e07584fdd10',
    'log|f6a65ed5d6f4472f7 f4018d5818c6601ab|f40701ee7292685df',
    'pow|f4032e342922c3a61 fc0474e25a85bac7c|f33951e20ccaa0830',
    'pow|f1666f3c7502bf9ac f3ff41217caf7cece|f0bd617f1d62a6ddf',
    'log|f1666f3c7502bf9ac f4018b7d8a024cfe0|fc06f9c9dfc1efe7d',
    'pow|f4023b5c7019113aa fc04228b5705d17dc|f387160d73a29bc4e',
    'pow|f72c0c8e898fcd406 f3fd8fb90f99999f9|f53c4e51e1d0c0e25',
    'log|f72c0c8e898fcd406 f400425658938fe5f|f408311bb587a35bb',
    'pow|f4020de0b6d5e85d6 f403a51a48f6fb248|f44ff26fa3b710702',
    'pow|f7d0d5ec52f32c79b fbfdd9767aa00883a|f23ad1b11fddd45d4',
    'log|f7d0d5ec52f32c79b f401a398303d9b12c|f4076875eb3008351',
    'pow|f40092228f0577f2a f4042e6db9edce0aa|f43d59d7b4c0fafac',
    'pow|f063385f1bc5cae9c fbfe61094e2d06db0|f67be528708e4ec6d',
    'log|f063385f1bc5cae9c f40339ab009140cc3|fc06ae53319f2508c',
    'pow|f4018cb70c8e1d2ae f401666cf8a546898|f40dab92bb25ed5bb',
    'pow|f44df3db34adc6ff6 f401ccc4e0a4dc7fd|f6376d2ee9bd487eb',
    'log|f44df3db34adc6ff6 f3ffcde316dd61ba6|f40572fe06a8acb72',
    'pow|f40211ea9625d49fb f40412867439f12e4|f4693a45cf9905146',
    'pow|f201698079bbe2752 fbfdbaf5704bfb3cd|f4db5186bc8b23005',
    'log|f201698079bbe2752 f402e7a99da1c13a0|fc06034e49ea1212c',
    'pow|f401657f7aec6eba4 fc01b2015fbac1390|f3ee200b3f161c48f',
    'pow|f3be101d16b5a94c2 f4008c5e7dab81f17|f335fcffd7dfe6e15',
    'log|f3be101d16b5a94c2 f40050187d18c4cf3|fc0474dcb065354b9',
    'pow|f3ff4862e31adcdb2 f4038405a74bd54f0|f407a36fc8e63fd32',
    'pow|f41609244612b8f26 fc03b8326dbcdb4fc|f184c540255e6302d',
    'log|f41609244612b8f26 f4023f25058e382b3|f401bc9bb4c554bf4',
    'pow|f402fdb5df4382fba f402f997569b2cd50|f43e11c10378b7a44',
    'pow|f31940e93e0794bb6 f3fefb3cf836bdd0c|f31b60a71906c0cb7',
    'log|f31940e93e0794bb6 f400183e4d08f02ba|fc06964f4a9cab2f6',
    'pow|f4027b1b264536ac2 f3ff79046a1f25920|f40430f1fbdfa8a09',
    'pow|f7a25cf69b2d49f11 fbf8153def93bef8d|f3f7160fa3adcc97b',
    'log|f7a25cf69b2d49f11 f4031a05768616aa5|f406c202e22fe3176',
    'pow|f402f08b7e80456c6 fc0484c072c0f67b4|f33eb56fea99237b7',
    'pow|f5ed4b85dff4a2b3c f3fc47a0ceb85929e|f44e0ff158980e9f8',
    'log|f5ed4b85dff4a2b3c f400ce7287783389b|f4070ac669eb05582',
    'pow|f3fdd0a0a42dde7a8 fc04022505f7a4648|f423b9fb58030e9eb',
    'pow|f2a977b863ddb978b f4001a2e5ad17d2e8|f10e34317191f9e41',
    'log|f2a977b863ddb978b f40224c0742e5dfc9|fc05abac191fc59e1',
    'pow|f402e2ec80d1babd4 fc0277d39e50641dc|f3d102315218627f2',
    'pow|f3153b603cbce8950 f3fe6e0135b44fe47|f357eafb0f1532ed9',
    'log|f3153b603cbce8950 f3fd7d71fe8394c10|f406481340f7c7052',
    'pow|f402a71a9b7966dd8 f4044dcbf12aefb8a|f49a562b7f7522a11',
    'pow|f612455b09352add3 f3ff6974a679cc4fe|f6ed2b830c99d2f3b',
    'log|f612455b09352add3 f3ff5a088fac8033c|f4093188cd207f518',
    'pow|f4022205cebe6b030 f4025d1090edc9a8c|f4219c9593d1571a0',
    'pow|f3f467829797f5923 f4054208d69f9dfbf|f0b0cbf1dad82b9bd',
    'log|f3f467829797f5923 f402afa3a14301964|fc006664ab674ff4c',
    'pow|f4027d78c3d8eaf34 f402ca9396e40b3a8|f4322ddf28bc3d22a',
    'pow|f7514285aa96ac02e fbff0a6c303ec436d|f08a0873389ced6ce',
    'log|f7514285aa96ac02e f401e5d490d55c8d3|f40722c7ebc185245',
    'pow|f40332d9592e17b09 fc002896ba01ec970|f3f5175a5b46ce2e9',
    'pow|f243b5fad91e58fe1 f3ff9639f4f0cefd4|f13f9a4604a760d1d',
    'log|f243b5fad91e58fe1 f4029b65534a520ae|fc05e131865c2e406',
    'pow|f4030ccb100d6f717 fc037825f913d8682|f39f3d23967b4356c',
    'pow|f51fa31f5dff4fc9b f3ff42bb8251e5f8f|f56af5afa47b0c5b7',
    'log|f51fa31f5dff4fc9b f3ff5fd86e4a44b0a|f4083aa38409bd264',
    'pow|f402353efe0dcf2e8 fc03afe50c500405a|f3a694c9ee56da19c',
    'pow|f3f47945024e7efde f40543e1cc9271946|f0b18a6750db8900f',
    'log|f3f47945024e7efde f3fe49367fdd165fc|f40306313d4e76ec4',
    'pow|f4028ed105a236dda f4030a42863c2c8e0|f43b7b49bb602287d',
    'pow|f75d687ed6fb6ca5e fbfcfc60a5777dc80|f328de69591b3dcda',
    'log|f75d687ed6fb6ca5e f4022967982d93180|f4070c2a2cbcfc8a9',
    'pow|f402771de3e3924fa fc0253ff2a269d188|f3d93473e616bb2fd',
    'pow|f35652b0ce166af4d f4003da6af734ccd9|f25c84f147219cee1',
    'log|f35652b0ce166af4d f401951fc4a3be3b6|fc04faa2217393d92',
    'pow|f40270d0449ba6b87 fc0414196b4f9dc86|f3853792b3009843c',
    'pow|f0064f456bd3f2717 f3feee4feb606c502|f0296c71066f51b15',
    'log|f0064f456bd3f2717 f4010f987c54508e0|fc07e7825512be037',
    'pow|f40240a8ddf54e89f fc047bac6ce4cf131|f36126acda4f8351a',
    'pow|f2388b3cef064138c fbff5f5c33ba734bf|f66e8b939eb56456a',
    'log|f2388b3cef064138c f3fc32ea89acf6d20|f4064bdd8d0095e39',
    'pow|f400dc82e15b6ea26 f402ac2937640e718|f4184ba1fc3ba18e1',
    'pow|f3ac1e2a23602f45c f401788db86e7d739|f21784b6e36665b55',
    'log|f3ac1e2a23602f45c f4025e525c725c436|fc037fe665a87baff',
    'pow|f401f8225b19cd50b fc041af6ba3e5a03b|f39599c13434d0351',
    'pow|f76d76d52927bae74 fbfdb1679ea8c14ed|f28b1d524ec4b384f',
    'log|f76d76d52927bae74 f40332c29e6d3f76d|f4069c5f04e0ebc4b',
    'pow|f401c9ba175bcf745 fbfff09b94ef657c0|f3f968876e36eb1b9',
    'pow|f2d26efc969493b9e f3ffc55c35c3bead1|f1ead325b55462c76',
    'log|f2d26efc969493b9e f4023662a19c63e38|fc056eac26cc878fd',
    'pow|f4023d709f856a823 fc03389ea8ea0d7eb|f3be3f9ae5754d4ad',
    'pow|f30b3df13d8dd0cee fc0012fb09b8e0048|f60a6c9b9235c1506',
    'log|f30b3df13d8dd0cee f4029a479214f9901|fc0508d81f40ef0ce',
    'pow|f4024a481c19e926d f400dd84e96c68bc0|f40b7a369eb2a7fc0',
    'pow|f0022bbc9b22834c9 fbf6f51eadda7e843|f402de981c2e84236',
    'log|f0022bbc9b22834c9 f4006958e6a8be67f|fc0854e25bd1466b7',
    'pow|f403055547401425a f402529297b7b2830|f4298de9655fbf411',
    'pow|f16557da213ebd352 f3fdc004e85b154d7|f2dbbd56b1e5af53f',
    'log|f16557da213ebd352 f402552f3b88475e4|fc0685dcb8b728fdc',
    'pow|f4031baebf07cf4e0 fc0485fdad19504d4|f334b88e470fd6f9a',
    'pow|f1670fc49177062d8 fbff3043bb72418da|f7140f4dab2531d92',
    'log|f1670fc49177062d8 f4021276e953f5690|fc06ac440794a4c39',
    'pow|f402cc3bc42a5fd18 fc02e37e19ba24768|f3c4d963679678261',
    'pow|f1e1671027a140648 f3fe821dfa1b92b25|f2668b567b7c9d09f',
    'log|f1e1671027a140648 f4002158160951006|fc07cc37ca4ddbd44',
    'pow|f3ff04e8e7b2df9c0 fc035cb7e3d288ec9|f3fe526afa933f0fc',
    'pow|f7323d007f9bb361f f3fe1a7d77db692f9|f5c307eb79780b9dd',
    'log|f7323d007f9bb361f f402cd9fae77f782c|f406a98d232d78f26',
    'pow|f4028075c58a34d59 f4032c19fa9da85b4|f442355e65fe19522',
    'pow|f39e1b763c493efb6 f4024694db6ffc374|f02276df23a06b8e8',
    'log|f39e1b763c493efb6 f40116dd79e885346|fc046ce4c7e9c5b4d',
    'pow|f4011445059bd0000 fc0258df823694070|f3e832b1741d51973',
    'pow|f0833048021e60884 f3fdbcea3453521ab|f27b75b3d72bd0a4d',
    'log|f0833048021e60884 f401be3c9c1e83e14|fc073e4b06e2ea071',
    'pow|f4033e42bf968838a f40410fc243fab0ac|f49227fabc9463a3b',
    'pow|f07a27de5a1df5f12 f3fd40c028d2c9bb7|f2e4cb07db47ebfcb',
    'log|f07a27de5a1df5f12 f4030c8947f64730d|fc06bac2cd898d210',
    'pow|f402b5d6d6ac75694 f40422fcbf56dd3ba|f4883765f6d4d71d5',
    'pow|f5d86c84eb66eac50 f3fe3c820e80c523c|f523a3fcd51f983bb',
    'log|f5d86c84eb66eac50 f4021fdcc66eadbac|f4062ad1027e18470',
    'pow|f4010bef870fafc14 fc04780efcee0c6b4|f39ddc0d0add0432c',
    'pow|f4780575037c4eeec fc01641e1c0d31299|f15d75b7f32205d73',
    'log|f4780575037c4eeec f403365116dcce1be|f403c4b44c9dfe153',
    'pow|f402f850fd25d96e3 fc03ace0d1eb3beb9|f39449bdd573a1458',
    'pow|f4478fe7ddd5251d4 f3ffbb4301c1c12d8|f47cb8136c4f932ff',
    'log|f4478fe7ddd5251d4 f401004ba654ec026|f40422551ba9b1769',
    'pow|f4033b1779145c463 f402515531a5b5b18|f42c40b8588f22a67',
    'pow|f2d206d9660f01057 fbffdc6dc87a8d961|f62f135db6e6d30d4',
    'log|f2d206d9660f01057 f40058a9f7d774856|fc06a534e2c6cdb7f',
    'ldexp|f0000000000000000 i0|f0000000000000000',
    'ldexp|f0000000000000000 i1|f0000000000000000',
    'ldexp|f0000000000000000 i-1|f0000000000000000',
    'ldexp|f0000000000000000 i3|f0000000000000000',
    'ldexp|f0000000000000000 i1000|f0000000000000000',
    'ldexp|f0000000000000000 i-1000|f0000000000000000',
    'ldexp|f0000000000000000 i1024|f0000000000000000',
    'ldexp|f0000000000000000 i-1074|f0000000000000000',
    'ldexp|f0000000000000000 i-1075|f0000000000000000',
    'ldexp|f0000000000000000 i2100|f0000000000000000',
    'ldexp|f0000000000000000 i-2100|f0000000000000000',
    'ldexp|f0000000000000000 i-513|f0000000000000000',
    'ldexp|f0000000000000000 i1099511627776|f0000000000000000',
    'ldexp|f0000000000000000 i-1099511627776|f0000000000000000',
    'ldexp|f0000000000000000 i9223372036854775807|f0000000000000000',
    'ldexp|f0000000000000000 i-9223372036854775808|f0000000000000000',
    'ldexp|f8000000000000000 i0|f8000000000000000',
    'ldexp|f8000000000000000 i1|f8000000000000000',
    'ldexp|f8000000000000000 i-1|f8000000000000000',
    'ldexp|f8000000000000000 i3|f8000000000000000',
    'ldexp|f8000000000000000 i1000|f8000000000000000',
    'ldexp|f8000000000000000 i-1000|f8000000000000000',
    'ldexp|f8000000000000000 i1024|f8000000000000000',
    'ldexp|f8000000000000000 i-1074|f8000000000000000',
    'ldexp|f8000000000000000 i-1075|f8000000000000000',
    'ldexp|f8000000000000000 i2100|f8000000000000000',
    'ldexp|f8000000000000000 i-2100|f8000000000000000',
    'ldexp|f8000000000000000 i-513|f8000000000000000',
    'ldexp|f8000000000000000 i1099511627776|f8000000000000000',
    'ldexp|f8000000000000000 i-1099511627776|f8000000000000000',
    'ldexp|f8000000000000000 i9223372036854775807|f8000000000000000',
    'ldexp|f8000000000000000 i-9223372036854775808|f8000000000000000',
    'ldexp|f3ff0000000000000 i0|f3ff0000000000000',
    'ldexp|f3ff0000000000000 i1|f4000000000000000',
    'ldexp|f3ff0000000000000 i-1|f3fe0000000000000',
    'ldexp|f3ff0000000000000 i3|f4020000000000000',
    'ldexp|f3ff0000000000000 i1000|f7e70000000000000',
    'ldexp|f3ff0000000000000 i-1000|f0170000000000000',
    'ldexp|f3ff0000000000000 i1024|!OverflowError:math range error',
    'ldexp|f3ff0000000000000 i-1074|f0000000000000001',
    'ldexp|f3ff0000000000000 i-1075|f0000000000000000',
    'ldexp|f3ff0000000000000 i2100|!OverflowError:math range error',
    'ldexp|f3ff0000000000000 i-2100|f0000000000000000',
    'ldexp|f3ff0000000000000 i-513|f1fe0000000000000',
    'ldexp|f3ff0000000000000 i1099511627776|!OverflowError:math range e' +
    'rror',
    'ldexp|f3ff0000000000000 i-1099511627776|f0000000000000000',
    'ldexp|f3ff0000000000000 i9223372036854775807|!OverflowError:math r' +
    'ange error',
    'ldexp|f3ff0000000000000 i-9223372036854775808|f0000000000000000',
    'ldexp|fbff0000000000000 i0|fbff0000000000000',
    'ldexp|fbff0000000000000 i1|fc000000000000000',
    'ldexp|fbff0000000000000 i-1|fbfe0000000000000',
    'ldexp|fbff0000000000000 i3|fc020000000000000',
    'ldexp|fbff0000000000000 i1000|ffe70000000000000',
    'ldexp|fbff0000000000000 i-1000|f8170000000000000',
    'ldexp|fbff0000000000000 i1024|!OverflowError:math range error',
    'ldexp|fbff0000000000000 i-1074|f8000000000000001',
    'ldexp|fbff0000000000000 i-1075|f8000000000000000',
    'ldexp|fbff0000000000000 i2100|!OverflowError:math range error',
    'ldexp|fbff0000000000000 i-2100|f8000000000000000',
    'ldexp|fbff0000000000000 i-513|f9fe0000000000000',
    'ldexp|fbff0000000000000 i1099511627776|!OverflowError:math range e' +
    'rror',
    'ldexp|fbff0000000000000 i-1099511627776|f8000000000000000',
    'ldexp|fbff0000000000000 i9223372036854775807|!OverflowError:math r' +
    'ange error',
    'ldexp|fbff0000000000000 i-9223372036854775808|f8000000000000000',
    'ldexp|f4004000000000000 i0|f4004000000000000',
    'ldexp|f4004000000000000 i1|f4014000000000000',
    'ldexp|f4004000000000000 i-1|f3ff4000000000000',
    'ldexp|f4004000000000000 i3|f4034000000000000',
    'ldexp|f4004000000000000 i1000|f7e84000000000000',
    'ldexp|f4004000000000000 i-1000|f0184000000000000',
    'ldexp|f4004000000000000 i1024|!OverflowError:math range error',
    'ldexp|f4004000000000000 i-1074|f0000000000000002',
    'ldexp|f4004000000000000 i-1075|f0000000000000001',
    'ldexp|f4004000000000000 i2100|!OverflowError:math range error',
    'ldexp|f4004000000000000 i-2100|f0000000000000000',
    'ldexp|f4004000000000000 i-513|f1ff4000000000000',
    'ldexp|f4004000000000000 i1099511627776|!OverflowError:math range e' +
    'rror',
    'ldexp|f4004000000000000 i-1099511627776|f0000000000000000',
    'ldexp|f4004000000000000 i9223372036854775807|!OverflowError:math r' +
    'ange error',
    'ldexp|f4004000000000000 i-9223372036854775808|f0000000000000000',
    'ldexp|fc008000000000000 i0|fc008000000000000',
    'ldexp|fc008000000000000 i1|fc018000000000000',
    'ldexp|fc008000000000000 i-1|fbff8000000000000',
    'ldexp|fc008000000000000 i3|fc038000000000000',
    'ldexp|fc008000000000000 i1000|ffe88000000000000',
    'ldexp|fc008000000000000 i-1000|f8188000000000000',
    'ldexp|fc008000000000000 i1024|!OverflowError:math range error',
    'ldexp|fc008000000000000 i-1074|f8000000000000003',
    'ldexp|fc008000000000000 i-1075|f8000000000000002',
    'ldexp|fc008000000000000 i2100|!OverflowError:math range error',
    'ldexp|fc008000000000000 i-2100|f8000000000000000',
    'ldexp|fc008000000000000 i-513|f9ff8000000000000',
    'ldexp|fc008000000000000 i1099511627776|!OverflowError:math range e' +
    'rror',
    'ldexp|fc008000000000000 i-1099511627776|f8000000000000000',
    'ldexp|fc008000000000000 i9223372036854775807|!OverflowError:math r' +
    'ange error',
    'ldexp|fc008000000000000 i-9223372036854775808|f8000000000000000',
    'ldexp|f3fe0000000000000 i0|f3fe0000000000000',
    'ldexp|f3fe0000000000000 i1|f3ff0000000000000',
    'ldexp|f3fe0000000000000 i-1|f3fd0000000000000',
    'ldexp|f3fe0000000000000 i3|f4010000000000000',
    'ldexp|f3fe0000000000000 i1000|f7e60000000000000',
    'ldexp|f3fe0000000000000 i-1000|f0160000000000000',
    'ldexp|f3fe0000000000000 i1024|f7fe0000000000000',
    'ldexp|f3fe0000000000000 i-1074|f0000000000000000',
    'ldexp|f3fe0000000000000 i-1075|f0000000000000000',
    'ldexp|f3fe0000000000000 i2100|!OverflowError:math range error',
    'ldexp|f3fe0000000000000 i-2100|f0000000000000000',
    'ldexp|f3fe0000000000000 i-513|f1fd0000000000000',
    'ldexp|f3fe0000000000000 i1099511627776|!OverflowError:math range e' +
    'rror',
    'ldexp|f3fe0000000000000 i-1099511627776|f0000000000000000',
    'ldexp|f3fe0000000000000 i9223372036854775807|!OverflowError:math r' +
    'ange error',
    'ldexp|f3fe0000000000000 i-9223372036854775808|f0000000000000000',
    'ldexp|f7ff0000000000000 i0|f7ff0000000000000',
    'ldexp|f7ff0000000000000 i1|f7ff0000000000000',
    'ldexp|f7ff0000000000000 i-1|f7ff0000000000000',
    'ldexp|f7ff0000000000000 i3|f7ff0000000000000',
    'ldexp|f7ff0000000000000 i1000|f7ff0000000000000',
    'ldexp|f7ff0000000000000 i-1000|f7ff0000000000000',
    'ldexp|f7ff0000000000000 i1024|f7ff0000000000000',
    'ldexp|f7ff0000000000000 i-1074|f7ff0000000000000',
    'ldexp|f7ff0000000000000 i-1075|f7ff0000000000000',
    'ldexp|f7ff0000000000000 i2100|f7ff0000000000000',
    'ldexp|f7ff0000000000000 i-2100|f7ff0000000000000',
    'ldexp|f7ff0000000000000 i-513|f7ff0000000000000',
    'ldexp|f7ff0000000000000 i1099511627776|f7ff0000000000000',
    'ldexp|f7ff0000000000000 i-1099511627776|f7ff0000000000000',
    'ldexp|f7ff0000000000000 i9223372036854775807|f7ff0000000000000',
    'ldexp|f7ff0000000000000 i-9223372036854775808|f7ff0000000000000',
    'ldexp|ffff0000000000000 i0|ffff0000000000000',
    'ldexp|ffff0000000000000 i1|ffff0000000000000',
    'ldexp|ffff0000000000000 i-1|ffff0000000000000',
    'ldexp|ffff0000000000000 i3|ffff0000000000000',
    'ldexp|ffff0000000000000 i1000|ffff0000000000000',
    'ldexp|ffff0000000000000 i-1000|ffff0000000000000',
    'ldexp|ffff0000000000000 i1024|ffff0000000000000',
    'ldexp|ffff0000000000000 i-1074|ffff0000000000000',
    'ldexp|ffff0000000000000 i-1075|ffff0000000000000',
    'ldexp|ffff0000000000000 i2100|ffff0000000000000',
    'ldexp|ffff0000000000000 i-2100|ffff0000000000000',
    'ldexp|ffff0000000000000 i-513|ffff0000000000000',
    'ldexp|ffff0000000000000 i1099511627776|ffff0000000000000',
    'ldexp|ffff0000000000000 i-1099511627776|ffff0000000000000',
    'ldexp|ffff0000000000000 i9223372036854775807|ffff0000000000000',
    'ldexp|ffff0000000000000 i-9223372036854775808|ffff0000000000000',
    'ldexp|nan i0|nan',
    'ldexp|nan i1|nan',
    'ldexp|nan i-1|nan',
    'ldexp|nan i3|nan',
    'ldexp|nan i1000|nan',
    'ldexp|nan i-1000|nan',
    'ldexp|nan i1024|nan',
    'ldexp|nan i-1074|nan',
    'ldexp|nan i-1075|nan',
    'ldexp|nan i2100|nan',
    'ldexp|nan i-2100|nan',
    'ldexp|nan i-513|nan',
    'ldexp|nan i1099511627776|nan',
    'ldexp|nan i-1099511627776|nan',
    'ldexp|nan i9223372036854775807|nan',
    'ldexp|nan i-9223372036854775808|nan',
    'ldexp|f0000000000000001 i0|f0000000000000001',
    'ldexp|f0000000000000001 i1|f0000000000000002',
    'ldexp|f0000000000000001 i-1|f0000000000000000',
    'ldexp|f0000000000000001 i3|f0000000000000008',
    'ldexp|f0000000000000001 i1000|f3b50000000000000',
    'ldexp|f0000000000000001 i-1000|f0000000000000000',
    'ldexp|f0000000000000001 i1024|f3cd0000000000000',
    'ldexp|f0000000000000001 i-1074|f0000000000000000',
    'ldexp|f0000000000000001 i-1075|f0000000000000000',
    'ldexp|f0000000000000001 i2100|!OverflowError:math range error',
    'ldexp|f0000000000000001 i-2100|f0000000000000000',
    'ldexp|f0000000000000001 i-513|f0000000000000000',
    'ldexp|f0000000000000001 i1099511627776|!OverflowError:math range e' +
    'rror',
    'ldexp|f0000000000000001 i-1099511627776|f0000000000000000',
    'ldexp|f0000000000000001 i9223372036854775807|!OverflowError:math r' +
    'ange error',
    'ldexp|f0000000000000001 i-9223372036854775808|f0000000000000000',
    'ldexp|fffefffffffffffff i0|fffefffffffffffff',
    'ldexp|fffefffffffffffff i1|!OverflowError:math range error',
    'ldexp|fffefffffffffffff i-1|fffdfffffffffffff',
    'ldexp|fffefffffffffffff i3|!OverflowError:math range error',
    'ldexp|fffefffffffffffff i1000|!OverflowError:math range error',
    'ldexp|fffefffffffffffff i-1000|fc16fffffffffffff',
    'ldexp|fffefffffffffffff i1024|!OverflowError:math range error',
    'ldexp|fffefffffffffffff i-1074|fbccfffffffffffff',
    'ldexp|fffefffffffffffff i-1075|fbcbfffffffffffff',
    'ldexp|fffefffffffffffff i2100|!OverflowError:math range error',
    'ldexp|fffefffffffffffff i-2100|f8000000000000000',
    'ldexp|fffefffffffffffff i-513|fdfdfffffffffffff',
    'ldexp|fffefffffffffffff i1099511627776|!OverflowError:math range e' +
    'rror',
    'ldexp|fffefffffffffffff i-1099511627776|f8000000000000000',
    'ldexp|fffefffffffffffff i9223372036854775807|!OverflowError:math r' +
    'ange error',
    'ldexp|fffefffffffffffff i-9223372036854775808|f8000000000000000',
    'ldexp|f01a56e1fc2f8f359 i0|f01a56e1fc2f8f359',
    'ldexp|f01a56e1fc2f8f359 i1|f01b56e1fc2f8f359',
    'ldexp|f01a56e1fc2f8f359 i-1|f01956e1fc2f8f359',
    'ldexp|f01a56e1fc2f8f359 i3|f01d56e1fc2f8f359',
    'ldexp|f01a56e1fc2f8f359 i1000|f40256e1fc2f8f359',
    'ldexp|f01a56e1fc2f8f359 i-1000|f0000000000000000',
    'ldexp|f01a56e1fc2f8f359 i1024|f41a56e1fc2f8f359',
    'ldexp|f01a56e1fc2f8f359 i-1074|f0000000000000000',
    'ldexp|f01a56e1fc2f8f359 i-1075|f0000000000000000',
    'ldexp|f01a56e1fc2f8f359 i2100|!OverflowError:math range error',
    'ldexp|f01a56e1fc2f8f359 i-2100|f0000000000000000',
    'ldexp|f01a56e1fc2f8f359 i-513|f0000000000000000',
    'ldexp|f01a56e1fc2f8f359 i1099511627776|!OverflowError:math range e' +
    'rror',
    'ldexp|f01a56e1fc2f8f359 i-1099511627776|f0000000000000000',
    'ldexp|f01a56e1fc2f8f359 i9223372036854775807|!OverflowError:math r' +
    'ange error',
    'ldexp|f01a56e1fc2f8f359 i-9223372036854775808|f0000000000000000',
    'ldexp|f1ed8000000000000 i0|f1ed8000000000000',
    'ldexp|f1ed8000000000000 i1|f1ee8000000000000',
    'ldexp|f1ed8000000000000 i-1|f1ec8000000000000',
    'ldexp|f1ed8000000000000 i3|f1f08000000000000',
    'ldexp|f1ed8000000000000 i1000|f5d58000000000000',
    'ldexp|f1ed8000000000000 i-1000|f0000000000000000',
    'ldexp|f1ed8000000000000 i1024|f5ed8000000000000',
    'ldexp|f1ed8000000000000 i-1074|f0000000000000000',
    'ldexp|f1ed8000000000000 i-1075|f0000000000000000',
    'ldexp|f1ed8000000000000 i2100|!OverflowError:math range error',
    'ldexp|f1ed8000000000000 i-2100|f0000000000000000',
    'ldexp|f1ed8000000000000 i-513|f00000000c0000000',
    'ldexp|f1ed8000000000000 i1099511627776|!OverflowError:math range e' +
    'rror',
    'ldexp|f1ed8000000000000 i-1099511627776|f0000000000000000',
    'ldexp|f1ed8000000000000 i9223372036854775807|!OverflowError:math r' +
    'ange error',
    'ldexp|f1ed8000000000000 i-9223372036854775808|f0000000000000000',
    'ldexp|f00000000000017b8 i0|f00000000000017b8',
    'ldexp|f00000000000017b8 i1|f0000000000002f70',
    'ldexp|f00000000000017b8 i-1|f0000000000000bdc',
    'ldexp|f00000000000017b8 i3|f000000000000bdc0',
    'ldexp|f00000000000017b8 i1000|f3c17b80000000000',
    'ldexp|f00000000000017b8 i-1000|f0000000000000000',
    'ldexp|f00000000000017b8 i1024|f3d97b80000000000',
    'ldexp|f00000000000017b8 i-1074|f0000000000000000',
    'ldexp|f00000000000017b8 i-1075|f0000000000000000',
    'ldexp|f00000000000017b8 i2100|!OverflowError:math range error',
    'ldexp|f00000000000017b8 i-2100|f0000000000000000',
    'ldexp|f00000000000017b8 i-513|f0000000000000000',
    'ldexp|f00000000000017b8 i1099511627776|!OverflowError:math range e' +
    'rror',
    'ldexp|f00000000000017b8 i-1099511627776|f0000000000000000',
    'ldexp|f00000000000017b8 i9223372036854775807|!OverflowError:math r' +
    'ange error',
    'ldexp|f00000000000017b8 i-9223372036854775808|f0000000000000000',
    'ldexp|feef6e7adec569f60 i-35|fecc6e7adec569f60',
    'ldexp|facd7fe5103135120 i-869|f8000000000000000',
    'ldexp|f7f517ca5231aac50 i326|!OverflowError:math range error',
    'ldexp|fabc5d910b0f7194a i152|fb545d910b0f7194a',
    'ldexp|fc685d67346cc89d0 i-914|f8d65d67346cc89d0',
    'ldexp|fa6ee4045183e9613 i500|fc62e4045183e9613',
    'ldexp|f56e780977ce21458 i150|f604780977ce21458',
    'ldexp|f73ac34b6ddfbd7e6 i-704|f47ac34b6ddfbd7e6',
    'ldexp|fdb22a8476dd84dab i533|ffc72a8476dd84dab',
    'ldexp|f024496d612bebb62 i105|f08d496d612bebb62',
    'ldexp|fa6f212814dd0810f i703|fd2e212814dd0810f',
    'ldexp|f5e00d95f4586705c i970|!OverflowError:math range error',
    'ldexp|f6d64d4d203a0eeea i-352|f5764d4d203a0eeea',
    'ldexp|fdfb56830848c7b0a i589|!OverflowError:math range error',
    'ldexp|f3da2fbc157f6f9b0 i-943|f02b2fbc157f6f9b0',
    'ldexp|f91732a3a428007b1 i1051|fd3232a3a428007b1',
    'ldexp|f321f7a2caf618542 i-350|f1c3f7a2caf618542',
    'ldexp|f8242e7fde86127be i154|f8be2e7fde86127be',
    'ldexp|fb6ad157154023d5b i415|fd09d157154023d5b',
    'ldexp|f6a4ac2f15fe14ab7 i900|!OverflowError:math range error',
    'ldexp|f7f559a8a1215c574 i-175|f74659a8a1215c574',
    'ldexp|f3ec45678e751e696 i1080|!OverflowError:math range error',
    'ldexp|feb611ff693bcd52c i258|ffb811ff693bcd52c',
    'ldexp|f1e752608a8d5d2fc i169|f29052608a8d5d2fc',
    'ldexp|f839626482ae1168b i22|f84f626482ae1168b',
    'ldexp|fe6939d358b04d788 i-719|fb9a39d358b04d788',
    'ldexp|f5c562fed4d20eba6 i566|f7fb62fed4d20eba6',
    'ldexp|f0293c358c3b9addc i-158|f0000000000000000',
    'ldexp|f35400d645b309987 i-695|f09d00d645b309987',
    'ldexp|f450f5240eebd2926 i819|f783f5240eebd2926',
    'ldexp|f2d09bf5fccc1fb73 i52|f3049bf5fccc1fb73',
    'ldexp|f1a01891fb18541e4 i-189|f0e31891fb18541e4',
    'ldexp|f5ecfdf4cd8e01ef4 i393|f775fdf4cd8e01ef4',
    'ldexp|f771061b61d98a491 i588|!OverflowError:math range error',
    'ldexp|f41b9f3ab3e9ba4c7 i530|f62d9f3ab3e9ba4c7',
    'ldexp|f52c19fb67fa9d922 i-157|f48f19fb67fa9d922',
    'ldexp|f75d3889c4ed3947a i959|!OverflowError:math range error',
    'ldexp|f3ae4d2636eaffc8e i-338|f25c4d2636eaffc8e',
    'ldexp|f49cc417e211ccd79 i-665|f203c417e211ccd79',
    'ldexp|f596f95a6cff6d158 i418|f738f95a6cff6d158',
    'ldexp|f0f266b5368dfad43 i1078|f52866b5368dfad43',
    'ldexp|f6dd364c45a93797e i92|f739364c45a93797e',
    'ldexp|fbc2300f06f856459 i-1067|f8000000000000000',
    'ldexp|fa564b69badbc0259 i216|fb2e4b69badbc0259',
    'ldexp|faa314340c7f222db i45|fad014340c7f222db',
    'ldexp|fdd038e815cdfeb61 i661|!OverflowError:math range error',
    'ldexp|fd3735d30dcf74b66 i-732|fa5b35d30dcf74b66',
    'ldexp|f62c7ead298dbb384 i648|!OverflowError:math range error',
    'ldexp|f37438cbcf1ad9d3b i-422|f1ce38cbcf1ad9d3b',
    'ldexp|fe6efdab4fe9dabb3 i-732|fb92fdab4fe9dabb3',
    'ldexp|fae080c456e443246 i-327|f99980c456e443246',
    'ldexp|ff80b25eed4e4d225 i34|ffa2b25eed4e4d225',
    'ldexp|f6216018121ae2192 i285|f73e6018121ae2192',
    'ldexp|f800161836c8a7591 i753|faee61836c8a75910',
    'ldexp|f124caeff8a2a6510 i-659|f0000000000000000',
    'ldexp|f28686e931a02ed40 i-454|f0c086e931a02ed40',
    'ldexp|fefc4463ef3e7e718 i879|!OverflowError:math range error',
    'ldexp|fa1798f74f34ad9fe i656|fca798f74f34ad9fe',
    'ldexp|f5544f14f50f9d9bc i457|f71d4f14f50f9d9bc',
    'ldexp|fe5508518c378c268 i-333|fd0808518c378c268',
    'ldexp|f81e1e0d765ceaf90 i-883|f8000000000000000',
    'ldexp|f946d379282e3e995 i-959|f8000000000000000',
    'ldexp|f32cd99d74b1d6cc7 i-603|f0d1d99d74b1d6cc7',
    'ldexp|f365af739e0bc7951 i165|f40aaf739e0bc7951',
    'ldexp|f1cb13e8c1cba5210 i-222|f0ed13e8c1cba5210',
    'ldexp|f6b1c65cb7f692fbf i989|!OverflowError:math range error',
    'ldexp|f406b183468d1a139 i-540|f1eab183468d1a139',
    'ldexp|f73c6cf44802fd21c i-240|f64c6cf44802fd21c',
    'ldexp|f07ae97c58dd2017e i-944|f0000000000000000',
    'ldexp|f29e04ade6b7f3cac i-820|f0000000000000000',
    'ldexp|f4084003193c6568e i309|f53d4003193c6568e',
    'ldexp|f9d02206b576fd417 i-864|f8000000000000000',
    'ldexp|f757010586c8c428b i159|f7f6010586c8c428b',
    'ldexp|f75f031fc31f93725 i-107|f6f4031fc31f93725',
    'ldexp|faf1bc09d09de35b8 i-431|f942bc09d09de35b8',
    'ldexp|fe703197a6dbc2245 i-197|fdab3197a6dbc2245',
    'ldexp|fd05483aa8766f790 i-100|fca1483aa8766f790',
    'ldexp|f0894f6e34000fcfc i-1054|f0000000000000000',
    'ldexp|fbb14378d37188829 i-736|f8d14378d37188829',
    'ldexp|fc547c6bd1c432c21 i967|!OverflowError:math range error',
    'nextafter|f3ff0000000000000 f4000000000000000 i0|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f4000000000000000 i1|f3ff0000000000001',
    'nextafter|f3ff0000000000000 f4000000000000000 i2|f3ff0000000000002',
    'nextafter|f3ff0000000000000 f4000000000000000 i3|f3ff0000000000003',
    'nextafter|f3ff0000000000000 f4000000000000000 i4|f3ff0000000000004',
    'nextafter|f3ff0000000000000 f4000000000000000 i8|f3ff0000000000008',
    'nextafter|f3ff0000000000000 f4000000000000000 i9|f3ff0000000000009',
    'nextafter|f3ff0000000000000 f4000000000000000 i1000000|f3ff0000000' +
    '0f4240',
    'nextafter|f3ff0000000000000 f4000000000000000 i4611686018427387904' +
    '|f4000000000000000',
    'nextafter|f3ff0000000000000 f4000000000000000 i9223372036854775807' +
    '|f4000000000000000',
    'nextafter|f3ff0000000000000 f4000000000000000 i9223372036854775808' +
    '|f4000000000000000',
    'nextafter|f3ff0000000000000 f4000000000000000 i1843773687445481062' +
    '4|f4000000000000000',
    'nextafter|f3ff0000000000000 f4000000000000000 i1844674407370955161' +
    '5|f4000000000000000',
    'nextafter|f3ff0000000000000 f4000000000000000 i1844674407370955161' +
    '6|f4000000000000000',
    'nextafter|f3ff0000000000000 f4000000000000000 i1000000000000000000' +
    '000000000000|f4000000000000000',
    'nextafter|f3ff0000000000000 f4000000000000000 i-1|!ValueError:step' +
    's must be a non-negative integer',
    'nextafter|f3ff0000000000000 f4000000000000000 i-100000000000000000' +
    '0000000000000|!ValueError:steps must be a non-negative integer',
    'nextafter|f3ff0000000000000 f0000000000000000 i0|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f0000000000000000 i1|f3fefffffffffffff',
    'nextafter|f3ff0000000000000 f0000000000000000 i2|f3feffffffffffffe',
    'nextafter|f3ff0000000000000 f0000000000000000 i3|f3feffffffffffffd',
    'nextafter|f3ff0000000000000 f0000000000000000 i4|f3feffffffffffffc',
    'nextafter|f3ff0000000000000 f0000000000000000 i8|f3feffffffffffff8',
    'nextafter|f3ff0000000000000 f0000000000000000 i9|f3feffffffffffff7',
    'nextafter|f3ff0000000000000 f0000000000000000 i1000000|f3fefffffff' +
    'f0bdc0',
    'nextafter|f3ff0000000000000 f0000000000000000 i4611686018427387904' +
    '|f0000000000000000',
    'nextafter|f3ff0000000000000 f0000000000000000 i9223372036854775807' +
    '|f0000000000000000',
    'nextafter|f3ff0000000000000 f0000000000000000 i9223372036854775808' +
    '|f0000000000000000',
    'nextafter|f3ff0000000000000 f0000000000000000 i1843773687445481062' +
    '4|f0000000000000000',
    'nextafter|f3ff0000000000000 f0000000000000000 i1844674407370955161' +
    '5|f0000000000000000',
    'nextafter|f3ff0000000000000 f0000000000000000 i1844674407370955161' +
    '6|f0000000000000000',
    'nextafter|f3ff0000000000000 f0000000000000000 i1000000000000000000' +
    '000000000000|f0000000000000000',
    'nextafter|f3ff0000000000000 f0000000000000000 i-1|!ValueError:step' +
    's must be a non-negative integer',
    'nextafter|f3ff0000000000000 f0000000000000000 i-100000000000000000' +
    '0000000000000|!ValueError:steps must be a non-negative integer',
    'nextafter|f0000000000000000 fbff0000000000000 i0|f0000000000000000',
    'nextafter|f0000000000000000 fbff0000000000000 i1|f8000000000000001',
    'nextafter|f0000000000000000 fbff0000000000000 i2|f8000000000000002',
    'nextafter|f0000000000000000 fbff0000000000000 i3|f8000000000000003',
    'nextafter|f0000000000000000 fbff0000000000000 i4|f8000000000000004',
    'nextafter|f0000000000000000 fbff0000000000000 i8|f8000000000000008',
    'nextafter|f0000000000000000 fbff0000000000000 i9|f8000000000000009',
    'nextafter|f0000000000000000 fbff0000000000000 i1000000|f8000000000' +
    '0f4240',
    'nextafter|f0000000000000000 fbff0000000000000 i4611686018427387904' +
    '|fbff0000000000000',
    'nextafter|f0000000000000000 fbff0000000000000 i9223372036854775807' +
    '|fbff0000000000000',
    'nextafter|f0000000000000000 fbff0000000000000 i9223372036854775808' +
    '|fbff0000000000000',
    'nextafter|f0000000000000000 fbff0000000000000 i1843773687445481062' +
    '4|fbff0000000000000',
    'nextafter|f0000000000000000 fbff0000000000000 i1844674407370955161' +
    '5|fbff0000000000000',
    'nextafter|f0000000000000000 fbff0000000000000 i1844674407370955161' +
    '6|fbff0000000000000',
    'nextafter|f0000000000000000 fbff0000000000000 i1000000000000000000' +
    '000000000000|fbff0000000000000',
    'nextafter|f0000000000000000 fbff0000000000000 i-1|!ValueError:step' +
    's must be a non-negative integer',
    'nextafter|f0000000000000000 fbff0000000000000 i-100000000000000000' +
    '0000000000000|!ValueError:steps must be a non-negative integer',
    'nextafter|f0000000000000001 f8000000000000001 i0|f0000000000000001',
    'nextafter|f0000000000000001 f8000000000000001 i1|f0000000000000000',
    'nextafter|f0000000000000001 f8000000000000001 i2|f8000000000000001',
    'nextafter|f0000000000000001 f8000000000000001 i3|f8000000000000001',
    'nextafter|f0000000000000001 f8000000000000001 i4|f8000000000000001',
    'nextafter|f0000000000000001 f8000000000000001 i8|f8000000000000001',
    'nextafter|f0000000000000001 f8000000000000001 i9|f8000000000000001',
    'nextafter|f0000000000000001 f8000000000000001 i1000000|f8000000000' +
    '000001',
    'nextafter|f0000000000000001 f8000000000000001 i4611686018427387904' +
    '|f8000000000000001',
    'nextafter|f0000000000000001 f8000000000000001 i9223372036854775807' +
    '|f8000000000000001',
    'nextafter|f0000000000000001 f8000000000000001 i9223372036854775808' +
    '|f8000000000000001',
    'nextafter|f0000000000000001 f8000000000000001 i1843773687445481062' +
    '4|f8000000000000001',
    'nextafter|f0000000000000001 f8000000000000001 i1844674407370955161' +
    '5|f8000000000000001',
    'nextafter|f0000000000000001 f8000000000000001 i1844674407370955161' +
    '6|f8000000000000001',
    'nextafter|f0000000000000001 f8000000000000001 i1000000000000000000' +
    '000000000000|f8000000000000001',
    'nextafter|f0000000000000001 f8000000000000001 i-1|!ValueError:step' +
    's must be a non-negative integer',
    'nextafter|f0000000000000001 f8000000000000001 i-100000000000000000' +
    '0000000000000|!ValueError:steps must be a non-negative integer',
    'nextafter|f8000000000000000 f0000000000000000 i0|f8000000000000000',
    'nextafter|f8000000000000000 f0000000000000000 i1|f0000000000000000',
    'nextafter|f8000000000000000 f0000000000000000 i2|f0000000000000000',
    'nextafter|f8000000000000000 f0000000000000000 i3|f0000000000000000',
    'nextafter|f8000000000000000 f0000000000000000 i4|f0000000000000000',
    'nextafter|f8000000000000000 f0000000000000000 i8|f0000000000000000',
    'nextafter|f8000000000000000 f0000000000000000 i9|f0000000000000000',
    'nextafter|f8000000000000000 f0000000000000000 i1000000|f0000000000' +
    '000000',
    'nextafter|f8000000000000000 f0000000000000000 i4611686018427387904' +
    '|f0000000000000000',
    'nextafter|f8000000000000000 f0000000000000000 i9223372036854775807' +
    '|f0000000000000000',
    'nextafter|f8000000000000000 f0000000000000000 i9223372036854775808' +
    '|f0000000000000000',
    'nextafter|f8000000000000000 f0000000000000000 i1843773687445481062' +
    '4|f0000000000000000',
    'nextafter|f8000000000000000 f0000000000000000 i1844674407370955161' +
    '5|f0000000000000000',
    'nextafter|f8000000000000000 f0000000000000000 i1844674407370955161' +
    '6|f0000000000000000',
    'nextafter|f8000000000000000 f0000000000000000 i1000000000000000000' +
    '000000000000|f0000000000000000',
    'nextafter|f8000000000000000 f0000000000000000 i-1|!ValueError:step' +
    's must be a non-negative integer',
    'nextafter|f8000000000000000 f0000000000000000 i-100000000000000000' +
    '0000000000000|!ValueError:steps must be a non-negative integer',
    'nextafter|f0000000000000000 f8000000000000000 i0|f0000000000000000',
    'nextafter|f0000000000000000 f8000000000000000 i1|f8000000000000000',
    'nextafter|f0000000000000000 f8000000000000000 i2|f8000000000000000',
    'nextafter|f0000000000000000 f8000000000000000 i3|f8000000000000000',
    'nextafter|f0000000000000000 f8000000000000000 i4|f8000000000000000',
    'nextafter|f0000000000000000 f8000000000000000 i8|f8000000000000000',
    'nextafter|f0000000000000000 f8000000000000000 i9|f8000000000000000',
    'nextafter|f0000000000000000 f8000000000000000 i1000000|f8000000000' +
    '000000',
    'nextafter|f0000000000000000 f8000000000000000 i4611686018427387904' +
    '|f8000000000000000',
    'nextafter|f0000000000000000 f8000000000000000 i9223372036854775807' +
    '|f8000000000000000',
    'nextafter|f0000000000000000 f8000000000000000 i9223372036854775808' +
    '|f8000000000000000',
    'nextafter|f0000000000000000 f8000000000000000 i1843773687445481062' +
    '4|f8000000000000000',
    'nextafter|f0000000000000000 f8000000000000000 i1844674407370955161' +
    '5|f8000000000000000',
    'nextafter|f0000000000000000 f8000000000000000 i1844674407370955161' +
    '6|f8000000000000000',
    'nextafter|f0000000000000000 f8000000000000000 i1000000000000000000' +
    '000000000000|f8000000000000000',
    'nextafter|f0000000000000000 f8000000000000000 i-1|!ValueError:step' +
    's must be a non-negative integer',
    'nextafter|f0000000000000000 f8000000000000000 i-100000000000000000' +
    '0000000000000|!ValueError:steps must be a non-negative integer',
    'nextafter|fffefffffffffffff f7fefffffffffffff i0|fffefffffffffffff',
    'nextafter|fffefffffffffffff f7fefffffffffffff i1|fffeffffffffffffe',
    'nextafter|fffefffffffffffff f7fefffffffffffff i2|fffeffffffffffffd',
    'nextafter|fffefffffffffffff f7fefffffffffffff i3|fffeffffffffffffc',
    'nextafter|fffefffffffffffff f7fefffffffffffff i4|fffeffffffffffffb',
    'nextafter|fffefffffffffffff f7fefffffffffffff i8|fffeffffffffffff7',
    'nextafter|fffefffffffffffff f7fefffffffffffff i9|fffeffffffffffff6',
    'nextafter|fffefffffffffffff f7fefffffffffffff i1000000|fffefffffff' +
    'f0bdbf',
    'nextafter|fffefffffffffffff f7fefffffffffffff i4611686018427387904' +
    '|fbfefffffffffffff',
    'nextafter|fffefffffffffffff f7fefffffffffffff i9223372036854775807' +
    '|f0010000000000000',
    'nextafter|fffefffffffffffff f7fefffffffffffff i9223372036854775808' +
    '|f0010000000000001',
    'nextafter|fffefffffffffffff f7fefffffffffffff i1843773687445481062' +
    '4|f7fefffffffffffff',
    'nextafter|fffefffffffffffff f7fefffffffffffff i1844674407370955161' +
    '5|f7fefffffffffffff',
    'nextafter|fffefffffffffffff f7fefffffffffffff i1844674407370955161' +
    '6|f7fefffffffffffff',
    'nextafter|fffefffffffffffff f7fefffffffffffff i1000000000000000000' +
    '000000000000|f7fefffffffffffff',
    'nextafter|fffefffffffffffff f7fefffffffffffff i-1|!ValueError:step' +
    's must be a non-negative integer',
    'nextafter|fffefffffffffffff f7fefffffffffffff i-100000000000000000' +
    '0000000000000|!ValueError:steps must be a non-negative integer',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i0|f7fefffffffffffff',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i1|f7ff0000000000000',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i2|f7ff0000000000000',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i3|f7ff0000000000000',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i4|f7ff0000000000000',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i8|f7ff0000000000000',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i9|f7ff0000000000000',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i1000000|f7ff0000000' +
    '000000',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i4611686018427387904' +
    '|f7ff0000000000000',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i9223372036854775807' +
    '|f7ff0000000000000',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i9223372036854775808' +
    '|f7ff0000000000000',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i1843773687445481062' +
    '4|f7ff0000000000000',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i1844674407370955161' +
    '5|f7ff0000000000000',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i1844674407370955161' +
    '6|f7ff0000000000000',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i1000000000000000000' +
    '000000000000|f7ff0000000000000',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i-1|!ValueError:step' +
    's must be a non-negative integer',
    'nextafter|f7fefffffffffffff f7ff0000000000000 i-100000000000000000' +
    '0000000000000|!ValueError:steps must be a non-negative integer',
    'nextafter|f0000000000000003 f8000000000000005 i0|f0000000000000003',
    'nextafter|f0000000000000003 f8000000000000005 i1|f0000000000000002',
    'nextafter|f0000000000000003 f8000000000000005 i2|f0000000000000001',
    'nextafter|f0000000000000003 f8000000000000005 i3|f0000000000000000',
    'nextafter|f0000000000000003 f8000000000000005 i4|f8000000000000001',
    'nextafter|f0000000000000003 f8000000000000005 i8|f8000000000000005',
    'nextafter|f0000000000000003 f8000000000000005 i9|f8000000000000005',
    'nextafter|f0000000000000003 f8000000000000005 i1000000|f8000000000' +
    '000005',
    'nextafter|f0000000000000003 f8000000000000005 i4611686018427387904' +
    '|f8000000000000005',
    'nextafter|f0000000000000003 f8000000000000005 i9223372036854775807' +
    '|f8000000000000005',
    'nextafter|f0000000000000003 f8000000000000005 i9223372036854775808' +
    '|f8000000000000005',
    'nextafter|f0000000000000003 f8000000000000005 i1843773687445481062' +
    '4|f8000000000000005',
    'nextafter|f0000000000000003 f8000000000000005 i1844674407370955161' +
    '5|f8000000000000005',
    'nextafter|f0000000000000003 f8000000000000005 i1844674407370955161' +
    '6|f8000000000000005',
    'nextafter|f0000000000000003 f8000000000000005 i1000000000000000000' +
    '000000000000|f8000000000000005',
    'nextafter|f0000000000000003 f8000000000000005 i-1|!ValueError:step' +
    's must be a non-negative integer',
    'nextafter|f0000000000000003 f8000000000000005 i-100000000000000000' +
    '0000000000000|!ValueError:steps must be a non-negative integer',
    'nextafter|nan f3ff0000000000000 i0|nan',
    'nextafter|nan f3ff0000000000000 i1|nan',
    'nextafter|nan f3ff0000000000000 i2|nan',
    'nextafter|nan f3ff0000000000000 i3|nan',
    'nextafter|nan f3ff0000000000000 i4|nan',
    'nextafter|nan f3ff0000000000000 i8|nan',
    'nextafter|nan f3ff0000000000000 i9|nan',
    'nextafter|nan f3ff0000000000000 i1000000|nan',
    'nextafter|nan f3ff0000000000000 i4611686018427387904|nan',
    'nextafter|nan f3ff0000000000000 i9223372036854775807|nan',
    'nextafter|nan f3ff0000000000000 i9223372036854775808|nan',
    'nextafter|nan f3ff0000000000000 i18437736874454810624|nan',
    'nextafter|nan f3ff0000000000000 i18446744073709551615|nan',
    'nextafter|nan f3ff0000000000000 i18446744073709551616|nan',
    'nextafter|nan f3ff0000000000000 i1000000000000000000000000000000|n' +
    'an',
    'nextafter|nan f3ff0000000000000 i-1|!ValueError:steps must be a no' +
    'n-negative integer',
    'nextafter|nan f3ff0000000000000 i-1000000000000000000000000000000|' +
    '!ValueError:steps must be a non-negative integer',
    'nextafter|f3ff0000000000000 nan i0|f3ff0000000000000',
    'nextafter|f3ff0000000000000 nan i1|nan',
    'nextafter|f3ff0000000000000 nan i2|nan',
    'nextafter|f3ff0000000000000 nan i3|nan',
    'nextafter|f3ff0000000000000 nan i4|nan',
    'nextafter|f3ff0000000000000 nan i8|nan',
    'nextafter|f3ff0000000000000 nan i9|nan',
    'nextafter|f3ff0000000000000 nan i1000000|nan',
    'nextafter|f3ff0000000000000 nan i4611686018427387904|nan',
    'nextafter|f3ff0000000000000 nan i9223372036854775807|nan',
    'nextafter|f3ff0000000000000 nan i9223372036854775808|nan',
    'nextafter|f3ff0000000000000 nan i18437736874454810624|nan',
    'nextafter|f3ff0000000000000 nan i18446744073709551615|nan',
    'nextafter|f3ff0000000000000 nan i18446744073709551616|nan',
    'nextafter|f3ff0000000000000 nan i1000000000000000000000000000000|n' +
    'an',
    'nextafter|f3ff0000000000000 nan i-1|!ValueError:steps must be a no' +
    'n-negative integer',
    'nextafter|f3ff0000000000000 nan i-1000000000000000000000000000000|' +
    '!ValueError:steps must be a non-negative integer',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i0|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i1|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i2|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i3|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i4|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i8|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i9|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i1000000|f3ff0000000' +
    '000000',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i4611686018427387904' +
    '|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i9223372036854775807' +
    '|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i9223372036854775808' +
    '|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i1843773687445481062' +
    '4|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i1844674407370955161' +
    '5|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i1844674407370955161' +
    '6|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i1000000000000000000' +
    '000000000000|f3ff0000000000000',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i-1|!ValueError:step' +
    's must be a non-negative integer',
    'nextafter|f3ff0000000000000 f3ff0000000000000 i-100000000000000000' +
    '0000000000000|!ValueError:steps must be a non-negative integer',
    'isclose|f0000000000000000 f3ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f0000000000000000 f3ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f0000000000000000 f3ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f0000000000000000 f3ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000000 f3ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000000 f3ff0000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|f0000000000000000 f3ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f0000000000000000 f4004000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f0000000000000000 f4004000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f0000000000000000 f4004000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f0000000000000000 f4004000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000000 f4004000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000000 f4004000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f0000000000000000 f4004000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f0000000000000000 f0000000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b1',
    'isclose|f0000000000000000 f0000000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b1',
    'isclose|f0000000000000000 f0000000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b1',
    'isclose|f0000000000000000 f0000000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000000 f0000000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000000 f0000000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|f0000000000000000 f0000000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f0000000000000000 f7ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f0000000000000000 f7ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f0000000000000000 f7ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f0000000000000000 f7ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000000 f7ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000000 f7ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f0000000000000000 f7ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|f0000000000000000 nan f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|f0000000000000000 nan f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|f0000000000000000 nan f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|f0000000000000000 nan fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000000 nan f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000000 nan nan f3ff0000000000000|b0',
    'isclose|f0000000000000000 nan f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|f8000000000000000 f3ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f8000000000000000 f3ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f8000000000000000 f3ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f8000000000000000 f3ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f8000000000000000 f3ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f8000000000000000 f3ff0000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|f8000000000000000 f3ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f8000000000000000 f4004000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f8000000000000000 f4004000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f8000000000000000 f4004000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f8000000000000000 f4004000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f8000000000000000 f4004000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f8000000000000000 f4004000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f8000000000000000 f4004000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f8000000000000000 f0000000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b1',
    'isclose|f8000000000000000 f0000000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b1',
    'isclose|f8000000000000000 f0000000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b1',
    'isclose|f8000000000000000 f0000000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f8000000000000000 f0000000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f8000000000000000 f0000000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|f8000000000000000 f0000000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f8000000000000000 f7ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f8000000000000000 f7ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f8000000000000000 f7ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f8000000000000000 f7ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f8000000000000000 f7ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f8000000000000000 f7ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f8000000000000000 f7ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|f8000000000000000 nan f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|f8000000000000000 nan f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|f8000000000000000 nan f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|f8000000000000000 nan fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f8000000000000000 nan f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f8000000000000000 nan nan f3ff0000000000000|b0',
    'isclose|f8000000000000000 nan f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|f3ff0000000000000 f3ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b1',
    'isclose|f3ff0000000000000 f3ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b1',
    'isclose|f3ff0000000000000 f3ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b1',
    'isclose|f3ff0000000000000 f3ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000000000000 f3ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000000000000 f3ff0000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|f3ff0000000000000 f3ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f3ff0000000000000 f4004000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f3ff0000000000000 f4004000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f3ff0000000000000 f4004000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f3ff0000000000000 f4004000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000000000000 f4004000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000000000000 f4004000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f3ff0000000000000 f4004000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f3ff0000000000000 f0000000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f3ff0000000000000 f0000000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f3ff0000000000000 f0000000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f3ff0000000000000 f0000000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000000000000 f0000000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000000000000 f0000000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|f3ff0000000000000 f0000000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f3ff0000000000000 f7ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f3ff0000000000000 f7ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f3ff0000000000000 f7ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f3ff0000000000000 f7ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000000000000 f7ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000000000000 f7ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f3ff0000000000000 f7ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|f3ff0000000000000 nan f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|f3ff0000000000000 nan f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|f3ff0000000000000 nan f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|f3ff0000000000000 nan fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000000000000 nan f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000000000000 nan nan f3ff0000000000000|b0',
    'isclose|f3ff0000000000000 nan f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|fbff0000000000000 f3ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|fbff0000000000000 f3ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|fbff0000000000000 f3ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|fbff0000000000000 f3ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fbff0000000000000 f3ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fbff0000000000000 f3ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|fbff0000000000000 f3ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|fbff0000000000000 f4004000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|fbff0000000000000 f4004000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|fbff0000000000000 f4004000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|fbff0000000000000 f4004000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fbff0000000000000 f4004000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fbff0000000000000 f4004000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|fbff0000000000000 f4004000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|fbff0000000000000 f0000000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|fbff0000000000000 f0000000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|fbff0000000000000 f0000000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|fbff0000000000000 f0000000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fbff0000000000000 f0000000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fbff0000000000000 f0000000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|fbff0000000000000 f0000000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|fbff0000000000000 f7ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|fbff0000000000000 f7ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|fbff0000000000000 f7ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|fbff0000000000000 f7ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fbff0000000000000 f7ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fbff0000000000000 f7ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|fbff0000000000000 f7ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|fbff0000000000000 nan f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|fbff0000000000000 nan f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|fbff0000000000000 nan f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|fbff0000000000000 nan fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|fbff0000000000000 nan f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|fbff0000000000000 nan nan f3ff0000000000000|b0',
    'isclose|fbff0000000000000 nan f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|f4004000000000000 f3ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f4004000000000000 f3ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f4004000000000000 f3ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f4004000000000000 f3ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f4004000000000000 f3ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f4004000000000000 f3ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f4004000000000000 f3ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f4004000000000000 f4004000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b1',
    'isclose|f4004000000000000 f4004000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b1',
    'isclose|f4004000000000000 f4004000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b1',
    'isclose|f4004000000000000 f4004000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f4004000000000000 f4004000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f4004000000000000 f4004000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|f4004000000000000 f4004000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f4004000000000000 f0000000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f4004000000000000 f0000000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f4004000000000000 f0000000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f4004000000000000 f0000000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f4004000000000000 f0000000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f4004000000000000 f0000000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f4004000000000000 f0000000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f4004000000000000 f7ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f4004000000000000 f7ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f4004000000000000 f7ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f4004000000000000 f7ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f4004000000000000 f7ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f4004000000000000 f7ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f4004000000000000 f7ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|f4004000000000000 nan f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|f4004000000000000 nan f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|f4004000000000000 nan f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|f4004000000000000 nan fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f4004000000000000 nan f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f4004000000000000 nan nan f3ff0000000000000|b0',
    'isclose|f4004000000000000 nan f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|fc008000000000000 f3ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|fc008000000000000 f3ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|fc008000000000000 f3ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|fc008000000000000 f3ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fc008000000000000 f3ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fc008000000000000 f3ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|fc008000000000000 f3ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|fc008000000000000 f4004000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|fc008000000000000 f4004000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|fc008000000000000 f4004000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|fc008000000000000 f4004000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fc008000000000000 f4004000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fc008000000000000 f4004000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|fc008000000000000 f4004000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|fc008000000000000 f0000000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|fc008000000000000 f0000000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|fc008000000000000 f0000000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|fc008000000000000 f0000000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fc008000000000000 f0000000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fc008000000000000 f0000000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|fc008000000000000 f0000000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|fc008000000000000 f7ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|fc008000000000000 f7ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|fc008000000000000 f7ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|fc008000000000000 f7ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fc008000000000000 f7ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fc008000000000000 f7ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|fc008000000000000 f7ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|fc008000000000000 nan f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|fc008000000000000 nan f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|fc008000000000000 nan f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|fc008000000000000 nan fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|fc008000000000000 nan f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|fc008000000000000 nan nan f3ff0000000000000|b0',
    'isclose|fc008000000000000 nan f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|f3fe0000000000000 f3ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f3fe0000000000000 f3ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f3fe0000000000000 f3ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b1',
    'isclose|f3fe0000000000000 f3ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3fe0000000000000 f3ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3fe0000000000000 f3ff0000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|f3fe0000000000000 f3ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f3fe0000000000000 f4004000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f3fe0000000000000 f4004000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f3fe0000000000000 f4004000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f3fe0000000000000 f4004000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3fe0000000000000 f4004000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3fe0000000000000 f4004000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f3fe0000000000000 f4004000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f3fe0000000000000 f0000000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f3fe0000000000000 f0000000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f3fe0000000000000 f0000000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b1',
    'isclose|f3fe0000000000000 f0000000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3fe0000000000000 f0000000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3fe0000000000000 f0000000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|f3fe0000000000000 f0000000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f3fe0000000000000 f7ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f3fe0000000000000 f7ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f3fe0000000000000 f7ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f3fe0000000000000 f7ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3fe0000000000000 f7ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3fe0000000000000 f7ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f3fe0000000000000 f7ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|f3fe0000000000000 nan f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|f3fe0000000000000 nan f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|f3fe0000000000000 nan f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|f3fe0000000000000 nan fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f3fe0000000000000 nan f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f3fe0000000000000 nan nan f3ff0000000000000|b0',
    'isclose|f3fe0000000000000 nan f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|f7ff0000000000000 f3ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f7ff0000000000000 f3ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f7ff0000000000000 f3ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f7ff0000000000000 f3ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f7ff0000000000000 f3ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f7ff0000000000000 f3ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f7ff0000000000000 f3ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|f7ff0000000000000 f4004000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f7ff0000000000000 f4004000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f7ff0000000000000 f4004000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f7ff0000000000000 f4004000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f7ff0000000000000 f4004000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f7ff0000000000000 f4004000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f7ff0000000000000 f4004000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|f7ff0000000000000 f0000000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f7ff0000000000000 f0000000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f7ff0000000000000 f0000000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f7ff0000000000000 f0000000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f7ff0000000000000 f0000000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f7ff0000000000000 f0000000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f7ff0000000000000 f0000000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|f7ff0000000000000 f7ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b1',
    'isclose|f7ff0000000000000 f7ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b1',
    'isclose|f7ff0000000000000 f7ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b1',
    'isclose|f7ff0000000000000 f7ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f7ff0000000000000 f7ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f7ff0000000000000 f7ff0000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|f7ff0000000000000 f7ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f7ff0000000000000 nan f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|f7ff0000000000000 nan f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|f7ff0000000000000 nan f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|f7ff0000000000000 nan fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f7ff0000000000000 nan f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f7ff0000000000000 nan nan f3ff0000000000000|b0',
    'isclose|f7ff0000000000000 nan f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|ffff0000000000000 f3ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|ffff0000000000000 f3ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|ffff0000000000000 f3ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|ffff0000000000000 f3ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|ffff0000000000000 f3ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|ffff0000000000000 f3ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|ffff0000000000000 f3ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|ffff0000000000000 f4004000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|ffff0000000000000 f4004000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|ffff0000000000000 f4004000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|ffff0000000000000 f4004000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|ffff0000000000000 f4004000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|ffff0000000000000 f4004000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|ffff0000000000000 f4004000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|ffff0000000000000 f0000000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|ffff0000000000000 f0000000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|ffff0000000000000 f0000000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|ffff0000000000000 f0000000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|ffff0000000000000 f0000000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|ffff0000000000000 f0000000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|ffff0000000000000 f0000000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|ffff0000000000000 f7ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|ffff0000000000000 f7ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|ffff0000000000000 f7ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|ffff0000000000000 f7ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|ffff0000000000000 f7ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|ffff0000000000000 f7ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|ffff0000000000000 f7ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|ffff0000000000000 nan f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|ffff0000000000000 nan f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|ffff0000000000000 nan f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|ffff0000000000000 nan fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|ffff0000000000000 nan f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|ffff0000000000000 nan nan f3ff0000000000000|b0',
    'isclose|ffff0000000000000 nan f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|nan f3ff0000000000000 f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|nan f3ff0000000000000 f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|nan f3ff0000000000000 f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|nan f3ff0000000000000 fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|nan f3ff0000000000000 f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|nan f3ff0000000000000 nan f3ff0000000000000|b0',
    'isclose|nan f3ff0000000000000 f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|nan f4004000000000000 f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|nan f4004000000000000 f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|nan f4004000000000000 f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|nan f4004000000000000 fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|nan f4004000000000000 f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|nan f4004000000000000 nan f3ff0000000000000|b0',
    'isclose|nan f4004000000000000 f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|nan f0000000000000000 f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|nan f0000000000000000 f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|nan f0000000000000000 f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|nan f0000000000000000 fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|nan f0000000000000000 f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|nan f0000000000000000 nan f3ff0000000000000|b0',
    'isclose|nan f0000000000000000 f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|nan f7ff0000000000000 f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|nan f7ff0000000000000 f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|nan f7ff0000000000000 f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|nan f7ff0000000000000 fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|nan f7ff0000000000000 f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|nan f7ff0000000000000 nan f3ff0000000000000|b0',
    'isclose|nan f7ff0000000000000 f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|nan nan f3e112e0be826d695 f0000000000000000|b0',
    'isclose|nan nan f0000000000000000 f3e112e0be826d695|b0',
    'isclose|nan nan f3e7ad7f29abcaf48 f3fe0000000000000|b0',
    'isclose|nan nan fbff0000000000000 f0000000000000000|!ValueError:to' +
    'lerances must be non-negative',
    'isclose|nan nan f0000000000000000 fbff0000000000000|!ValueError:to' +
    'lerances must be non-negative',
    'isclose|nan nan nan f3ff0000000000000|b0',
    'isclose|nan nan f7ff0000000000000 f0000000000000000|b0',
    'isclose|f0000000000000001 f3ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f0000000000000001 f3ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f0000000000000001 f3ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f0000000000000001 f3ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000001 f3ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000001 f3ff0000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|f0000000000000001 f3ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f0000000000000001 f4004000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f0000000000000001 f4004000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f0000000000000001 f4004000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f0000000000000001 f4004000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000001 f4004000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000001 f4004000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f0000000000000001 f4004000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f0000000000000001 f0000000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f0000000000000001 f0000000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b1',
    'isclose|f0000000000000001 f0000000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b1',
    'isclose|f0000000000000001 f0000000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000001 f0000000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000001 f0000000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|f0000000000000001 f0000000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f0000000000000001 f7ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f0000000000000001 f7ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f0000000000000001 f7ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f0000000000000001 f7ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000001 f7ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000001 f7ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f0000000000000001 f7ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|f0000000000000001 nan f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|f0000000000000001 nan f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|f0000000000000001 nan f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|f0000000000000001 nan fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000001 nan f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f0000000000000001 nan nan f3ff0000000000000|b0',
    'isclose|f0000000000000001 nan f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|fffefffffffffffff f3ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|fffefffffffffffff f3ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|fffefffffffffffff f3ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|fffefffffffffffff f3ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fffefffffffffffff f3ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fffefffffffffffff f3ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|fffefffffffffffff f3ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|fffefffffffffffff f4004000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|fffefffffffffffff f4004000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|fffefffffffffffff f4004000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|fffefffffffffffff f4004000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fffefffffffffffff f4004000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fffefffffffffffff f4004000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|fffefffffffffffff f4004000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|fffefffffffffffff f0000000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|fffefffffffffffff f0000000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|fffefffffffffffff f0000000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|fffefffffffffffff f0000000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fffefffffffffffff f0000000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fffefffffffffffff f0000000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|fffefffffffffffff f0000000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|fffefffffffffffff f7ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|fffefffffffffffff f7ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|fffefffffffffffff f7ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|fffefffffffffffff f7ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fffefffffffffffff f7ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|fffefffffffffffff f7ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|fffefffffffffffff f7ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|fffefffffffffffff nan f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|fffefffffffffffff nan f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|fffefffffffffffff nan f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|fffefffffffffffff nan fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|fffefffffffffffff nan f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|fffefffffffffffff nan nan f3ff0000000000000|b0',
    'isclose|fffefffffffffffff nan f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|f3ff000000006df38 f3ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b1',
    'isclose|f3ff000000006df38 f3ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b1',
    'isclose|f3ff000000006df38 f3ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b1',
    'isclose|f3ff000000006df38 f3ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff000000006df38 f3ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff000000006df38 f3ff0000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|f3ff000000006df38 f3ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f3ff000000006df38 f4004000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f3ff000000006df38 f4004000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f3ff000000006df38 f4004000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f3ff000000006df38 f4004000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff000000006df38 f4004000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff000000006df38 f4004000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f3ff000000006df38 f4004000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f3ff000000006df38 f0000000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f3ff000000006df38 f0000000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f3ff000000006df38 f0000000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f3ff000000006df38 f0000000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff000000006df38 f0000000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff000000006df38 f0000000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f3ff000000006df38 f0000000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f3ff000000006df38 f7ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f3ff000000006df38 f7ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f3ff000000006df38 f7ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f3ff000000006df38 f7ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff000000006df38 f7ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff000000006df38 f7ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f3ff000000006df38 f7ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|f3ff000000006df38 nan f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|f3ff000000006df38 nan f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|f3ff000000006df38 nan f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|f3ff000000006df38 nan fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f3ff000000006df38 nan f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f3ff000000006df38 nan nan f3ff0000000000000|b0',
    'isclose|f3ff000000006df38 nan f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|f3ff0000002af31dc f3ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f3ff0000002af31dc f3ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f3ff0000002af31dc f3ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b1',
    'isclose|f3ff0000002af31dc f3ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000002af31dc f3ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000002af31dc f3ff0000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|f3ff0000002af31dc f3ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f3ff0000002af31dc f4004000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f3ff0000002af31dc f4004000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f3ff0000002af31dc f4004000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f3ff0000002af31dc f4004000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000002af31dc f4004000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000002af31dc f4004000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f3ff0000002af31dc f4004000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f3ff0000002af31dc f0000000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f3ff0000002af31dc f0000000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f3ff0000002af31dc f0000000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f3ff0000002af31dc f0000000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000002af31dc f0000000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000002af31dc f0000000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f3ff0000002af31dc f0000000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f3ff0000002af31dc f7ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f3ff0000002af31dc f7ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f3ff0000002af31dc f7ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f3ff0000002af31dc f7ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000002af31dc f7ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000002af31dc f7ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f3ff0000002af31dc f7ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|f3ff0000002af31dc nan f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|f3ff0000002af31dc nan f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|f3ff0000002af31dc nan f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|f3ff0000002af31dc nan fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000002af31dc nan f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f3ff0000002af31dc nan nan f3ff0000000000000|b0',
    'isclose|f3ff0000002af31dc nan f7ff0000000000000 f0000000000000000|' +
    'b0',
    'isclose|f400400000d6bf94d f3ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f400400000d6bf94d f3ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f400400000d6bf94d f3ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f400400000d6bf94d f3ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f400400000d6bf94d f3ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f400400000d6bf94d f3ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f400400000d6bf94d f3ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f400400000d6bf94d f4004000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f400400000d6bf94d f4004000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f400400000d6bf94d f4004000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b1',
    'isclose|f400400000d6bf94d f4004000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f400400000d6bf94d f4004000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f400400000d6bf94d f4004000000000000 nan f3ff0000000000000|' +
    'b1',
    'isclose|f400400000d6bf94d f4004000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f400400000d6bf94d f0000000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f400400000d6bf94d f0000000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f400400000d6bf94d f0000000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f400400000d6bf94d f0000000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f400400000d6bf94d f0000000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f400400000d6bf94d f0000000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f400400000d6bf94d f0000000000000000 f7ff0000000000000 f000' +
    '0000000000000|b1',
    'isclose|f400400000d6bf94d f7ff0000000000000 f3e112e0be826d695 f000' +
    '0000000000000|b0',
    'isclose|f400400000d6bf94d f7ff0000000000000 f0000000000000000 f3e1' +
    '12e0be826d695|b0',
    'isclose|f400400000d6bf94d f7ff0000000000000 f3e7ad7f29abcaf48 f3fe' +
    '0000000000000|b0',
    'isclose|f400400000d6bf94d f7ff0000000000000 fbff0000000000000 f000' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f400400000d6bf94d f7ff0000000000000 f0000000000000000 fbff' +
    '0000000000000|!ValueError:tolerances must be non-negative',
    'isclose|f400400000d6bf94d f7ff0000000000000 nan f3ff0000000000000|' +
    'b0',
    'isclose|f400400000d6bf94d f7ff0000000000000 f7ff0000000000000 f000' +
    '0000000000000|b0',
    'isclose|f400400000d6bf94d nan f3e112e0be826d695 f0000000000000000|' +
    'b0',
    'isclose|f400400000d6bf94d nan f0000000000000000 f3e112e0be826d695|' +
    'b0',
    'isclose|f400400000d6bf94d nan f3e7ad7f29abcaf48 f3fe0000000000000|' +
    'b0',
    'isclose|f400400000d6bf94d nan fbff0000000000000 f0000000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f400400000d6bf94d nan f0000000000000000 fbff0000000000000|' +
    '!ValueError:tolerances must be non-negative',
    'isclose|f400400000d6bf94d nan nan f3ff0000000000000|b0',
    'isclose|f400400000d6bf94d nan f7ff0000000000000 f0000000000000000|' +
    'b0',
    'hypots||f0000000000000000',
    'fsum||f0000000000000000',
    'prod||f3ff0000000000000',
    'dist|/|f0000000000000000',
    'dist|/|f0000000000000000',
    'sumprod|/|f0000000000000000',
    'sumprod|/|f0000000000000000',
    'sumprod|/|f0000000000000000',
    'hypots|f0000000000000000|f0000000000000000',
    'fsum|f0000000000000000|f0000000000000000',
    'prod|f0000000000000000|f0000000000000000',
    'dist|f0000000000000000/fc0385cfa1150413c|f40385cfa1150413c',
    'dist|f0000000000000000/f0000000000000000|f0000000000000000',
    'sumprod|f0000000000000000/fc0385cfa1150413c|f0000000000000000',
    'sumprod|f0000000000000000/f0000000000000000|f0000000000000000',
    'sumprod|f0000000000000000/f8000000000000000|f0000000000000000',
    'hypots|f8000000000000000|f0000000000000000',
    'fsum|f8000000000000000|f0000000000000000',
    'prod|f8000000000000000|f8000000000000000',
    'dist|f8000000000000000/f87d6dbb93122f17b|f07d6dbb93122f17b',
    'dist|f8000000000000000/f8000000000000000|f0000000000000000',
    'sumprod|f8000000000000000/f87d6dbb93122f17b|f0000000000000000',
    'sumprod|f8000000000000000/f8000000000000000|f0000000000000000',
    'sumprod|f8000000000000000/f0000000000000000|f0000000000000000',
    'hypots|f4008000000000000|f4008000000000000',
    'fsum|f4008000000000000|f4008000000000000',
    'prod|f4008000000000000|f4008000000000000',
    'dist|f4008000000000000/f4115d9eea5c84bb0|f4115d9e2a5c84bb0',
    'dist|f4008000000000000/f4008000000000000|f0000000000000000',
    'sumprod|f4008000000000000/f4115d9eea5c84bb0|f41306372fc5638c4',
    'sumprod|f4008000000000000/f4008000000000000|f4022000000000000',
    'sumprod|f4008000000000000/fc008000000000000|fc022000000000000',
    'hypots|f7ff0000000000000|f7ff0000000000000',
    'fsum|f7ff0000000000000|f7ff0000000000000',
    'prod|f7ff0000000000000|f7ff0000000000000',
    'dist|f7ff0000000000000/f4128643748716792|f7ff0000000000000',
    'dist|f7ff0000000000000/f7ff0000000000000|nan',
    'sumprod|f7ff0000000000000/f4128643748716792|f7ff0000000000000',
    'sumprod|f7ff0000000000000/f7ff0000000000000|f7ff0000000000000',
    'sumprod|f7ff0000000000000/ffff0000000000000|ffff0000000000000',
    'hypots|nan|nan',
    'fsum|nan|nan',
    'prod|nan|nan',
    'dist|nan/f4040bc5b1c79de7c|nan',
    'dist|nan/nan|nan',
    'sumprod|nan/f4040bc5b1c79de7c|nan',
    'sumprod|nan/nan|nan',
    'sumprod|nan/nan|nan',
    'hypots|f7ff0000000000000 nan|f7ff0000000000000',
    'fsum|f7ff0000000000000 nan|nan',
    'prod|f7ff0000000000000 nan|nan',
    'dist|f7ff0000000000000 nan/fc039c90e5f9c31f0 fc0430aac90bc7740|f7f' +
    'f0000000000000',
    'dist|f7ff0000000000000 nan/nan f7ff0000000000000|nan',
    'sumprod|f7ff0000000000000 nan/fc039c90e5f9c31f0 fc0430aac90bc7740|' +
    'nan',
    'sumprod|f7ff0000000000000 nan/nan f7ff0000000000000|nan',
    'sumprod|f7ff0000000000000 nan/ffff0000000000000 nan|nan',
    'hypots|nan ffff0000000000000|f7ff0000000000000',
    'fsum|nan ffff0000000000000|nan',
    'prod|nan ffff0000000000000|nan',
    'dist|nan ffff0000000000000/fc106bae1bcbedcf4 fbb82757a8280da37|f7f' +
    'f0000000000000',
    'dist|nan ffff0000000000000/ffff0000000000000 nan|nan',
    'sumprod|nan ffff0000000000000/fc106bae1bcbedcf4 fbb82757a8280da37|' +
    'nan',
    'sumprod|nan ffff0000000000000/ffff0000000000000 nan|nan',
    'sumprod|nan ffff0000000000000/nan f7ff0000000000000|nan',
    'hypots|f7ff0000000000000 ffff0000000000000|f7ff0000000000000',
    'fsum|f7ff0000000000000 ffff0000000000000|!ValueError:-inf + inf in' +
    ' fsum',
    'prod|f7ff0000000000000 ffff0000000000000|ffff0000000000000',
    'dist|f7ff0000000000000 ffff0000000000000/f6734894abf871f42 f40388c' +
    '0c2b21ada4|f7ff0000000000000',
    'dist|f7ff0000000000000 ffff0000000000000/ffff0000000000000 f7ff000' +
    '0000000000|f7ff0000000000000',
    'sumprod|f7ff0000000000000 ffff0000000000000/f6734894abf871f42 f403' +
    '88c0c2b21ada4|nan',
    'sumprod|f7ff0000000000000 ffff0000000000000/ffff0000000000000 f7ff' +
    '0000000000000|ffff0000000000000',
    'sumprod|f7ff0000000000000 ffff0000000000000/ffff0000000000000 f7ff' +
    '0000000000000|ffff0000000000000',
    'hypots|f4008000000000000 f4010000000000000|f4014000000000000',
    'fsum|f4008000000000000 f4010000000000000|f401c000000000000',
    'prod|f4008000000000000 f4010000000000000|f4028000000000000',
    'dist|f4008000000000000 f4010000000000000/f41240ec44250cb5a fbbd509' +
    '5cda6764b6|f41240ebe425263c7',
    'dist|f4008000000000000 f4010000000000000/f4010000000000000 f400800' +
    '0000000000|f3ff6a09e667f3bcd',
    'sumprod|f4008000000000000 f4010000000000000/f41240ec44250cb5a fbbd' +
    '5095cda6764b6|f413e162663793107',
    'sumprod|f4008000000000000 f4010000000000000/f4010000000000000 f400' +
    '8000000000000|f4038000000000000',
    'sumprod|f4008000000000000 f4010000000000000/fc008000000000000 fc01' +
    '0000000000000|fc039000000000000',
    'hypots|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0|f7fe92c80954c51f5',
    'fsum|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0|!OverflowError:intermedia' +
    'te overflow in fsum',
    'prod|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0|f7ff0000000000000',
    'dist|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0/f23a52780a5026f28 f4032f2' +
    'dbe8ca4114|f7fe92c80954c51f5',
    'dist|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0/f7fe1ccf385ebc8a0 f7fe1cc' +
    'f385ebc8a0|f0000000000000000',
    'sumprod|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0/f23a52780a5026f28 f403' +
    '2f2dbe8ca4114|f7ff0000000000000',
    'sumprod|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0/f7fe1ccf385ebc8a0 f7fe' +
    '1ccf385ebc8a0|f7ff0000000000000',
    'sumprod|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0/fffe1ccf385ebc8a0 fffe' +
    '1ccf385ebc8a0|ffff0000000000000',
    'hypots|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0 fffe1ccf385ebc8a0|f7fee' +
    'd4df0150215a',
    'fsum|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0 fffe1ccf385ebc8a0|!Overfl' +
    'owError:intermediate overflow in fsum',
    'prod|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0 fffe1ccf385ebc8a0|ffff000' +
    '0000000000',
    'dist|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0 fffe1ccf385ebc8a0/fc12322' +
    '8c93915412 f3e004b09dc28d387 f3cc4bb695e2c791b|f7feed4df0150215a',
    'dist|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0 fffe1ccf385ebc8a0/f7fe1cc' +
    'f385ebc8a0 fffe1ccf385ebc8a0 f7fe1ccf385ebc8a0|f7ff0000000000000',
    'sumprod|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0 fffe1ccf385ebc8a0/fc12' +
    '3228c93915412 f3e004b09dc28d387 f3cc4bb695e2c791b|ffff000000000000' +
    '0',
    'sumprod|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0 fffe1ccf385ebc8a0/fffe' +
    '1ccf385ebc8a0 f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0|nan',
    'sumprod|f7fe1ccf385ebc8a0 f7fe1ccf385ebc8a0 fffe1ccf385ebc8a0/fffe' +
    '1ccf385ebc8a0 fffe1ccf385ebc8a0 f7fe1ccf385ebc8a0|ffff000000000000' +
    '0',
    'hypots|f0000000000000001 f0000000000000001|f0000000000000001',
    'fsum|f0000000000000001 f0000000000000001|f0000000000000002',
    'prod|f0000000000000001 f0000000000000001|f0000000000000000',
    'dist|f0000000000000001 f0000000000000001/ffa2778e97df120d4 f403f7a' +
    '55597bfc08|f7a2778e97df120d4',
    'dist|f0000000000000001 f0000000000000001/f0000000000000001 f000000' +
    '0000000001|f0000000000000000',
    'sumprod|f0000000000000001 f0000000000000001/ffa2778e97df120d4 f403' +
    'f7a55597bfc08|fb70778e97df120d4',
    'sumprod|f0000000000000001 f0000000000000001/f0000000000000001 f000' +
    '0000000000001|f0000000000000000',
    'sumprod|f0000000000000001 f0000000000000001/f8000000000000001 f800' +
    '0000000000001|f0000000000000000',
    'hypots|f00000000000017b8 f0000000000001fa0 f0000000000004f10|f0000' +
    '000000005865',
    'fsum|f00000000000017b8 f0000000000001fa0 f0000000000004f10|f000000' +
    '0000008668',
    'prod|f00000000000017b8 f0000000000001fa0 f0000000000004f10|f000000' +
    '0000000000',
    'dist|f00000000000017b8 f0000000000001fa0 f0000000000004f10/f404106' +
    '4f50917102 fc03f47859c025697 f47af94276dcfc686|f47af94276dcfc686',
    'dist|f00000000000017b8 f0000000000001fa0 f0000000000004f10/f000000' +
    '0000001fa0 f0000000000004f10 f00000000000017b8|f0000000000004952',
    'sumprod|f00000000000017b8 f0000000000001fa0 f0000000000004f10/f404' +
    '1064f50917102 fc03f47859c025697 f47af94276dcfc686|f05738162dab3f68' +
    '0',
    'sumprod|f00000000000017b8 f0000000000001fa0 f0000000000004f10/f000' +
    '0000000004f10 f0000000000001fa0 f00000000000017b8|f000000000000000' +
    '0',
    'sumprod|f00000000000017b8 f0000000000001fa0 f0000000000004f10/f800' +
    '00000000017b8 f8000000000001fa0 f8000000000004f10|f000000000000000' +
    '0',
    'hypots|f000012688b70e62b f01a56e1fc2f8f359|f01a56e1fc2f8f359',
    'fsum|f000012688b70e62b f01a56e1fc2f8f359|f01a56e1fc302279f',
    'prod|f000012688b70e62b f01a56e1fc2f8f359|f0000000000000000',
    'dist|f000012688b70e62b f01a56e1fc2f8f359/f40201924c74c546c fbfd581' +
    'ce4619ec00|f40201cbbd738ceb3',
    'dist|f000012688b70e62b f01a56e1fc2f8f359/f01a56e1fc2f8f359 f000012' +
    '688b70e62b|f01ae4e8d12691ddf',
    'sumprod|f000012688b70e62b f01a56e1fc2f8f359/f40201924c74c546c fbfd' +
    '581ce4619ec00|f818cce65d68fd061',
    'sumprod|f000012688b70e62b f01a56e1fc2f8f359/f01a56e1fc2f8f359 f000' +
    '012688b70e62b|f0000000000000000',
    'sumprod|f000012688b70e62b f01a56e1fc2f8f359/f800012688b70e62b f81a' +
    '56e1fc2f8f359|f0000000000000000',
    'hypots|f3fb999999999999a f3fb999999999999a f3fb999999999999a f3fb9' +
    '99999999999a f3fb999999999999a f3fb999999999999a f3fb999999999999a' +
    ' f3fb999999999999a f3fb999999999999a f3fb999999999999a|f3fd43d1362' +
    '48490f',
    'fsum|f3fb999999999999a f3fb999999999999a f3fb999999999999a f3fb999' +
    '999999999a f3fb999999999999a f3fb999999999999a f3fb999999999999a f' +
    '3fb999999999999a f3fb999999999999a f3fb999999999999a|f3ff000000000' +
    '0000',
    'prod|f3fb999999999999a f3fb999999999999a f3fb999999999999a f3fb999' +
    '999999999a f3fb999999999999a f3fb999999999999a f3fb999999999999a f' +
    '3fb999999999999a f3fb999999999999a f3fb999999999999a|f3ddb7cdfd9d7' +
    'bdbf',
    'dist|f3fb999999999999a f3fb999999999999a f3fb999999999999a f3fb999' +
    '999999999a f3fb999999999999a f3fb999999999999a f3fb999999999999a f' +
    '3fb999999999999a f3fb999999999999a f3fb999999999999a/f4042c45614c5' +
    '5d5c f4019b487e0ac7298 f5b4651f7e68170a3 fc10297135f1f40c0 fc01e11' +
    'fb430c3560 fbff861496431e340 fcf277665aa94b2cd fc041afb90fe7d8de f' +
    'b98b0644db166788 f4024dabd48c586e8|f5b4651f7e68170a3',
    'dist|f3fb999999999999a f3fb999999999999a f3fb999999999999a f3fb999' +
    '999999999a f3fb999999999999a f3fb999999999999a f3fb999999999999a f' +
    '3fb999999999999a f3fb999999999999a f3fb999999999999a/f3fb999999999' +
    '999a f3fb999999999999a f3fb999999999999a f3fb999999999999a f3fb999' +
    '999999999a f3fb999999999999a f3fb999999999999a f3fb999999999999a f' +
    '3fb999999999999a f3fb999999999999a|f0000000000000000',
    'sumprod|f3fb999999999999a f3fb999999999999a f3fb999999999999a f3fb' +
    '999999999999a f3fb999999999999a f3fb999999999999a f3fb999999999999' +
    'a f3fb999999999999a f3fb999999999999a f3fb999999999999a/f4042c4561' +
    '4c55d5c f4019b487e0ac7298 f5b4651f7e68170a3 fc10297135f1f40c0 fc01' +
    'e11fb430c3560 fbff861496431e340 fcf277665aa94b2cd fc041afb90fe7d8d' +
    'e fb98b0644db166788 f4024dabd48c586e8|f5b11db2cb8678d4f',
    'sumprod|f3fb999999999999a f3fb999999999999a f3fb999999999999a f3fb' +
    '999999999999a f3fb999999999999a f3fb999999999999a f3fb999999999999' +
    'a f3fb999999999999a f3fb999999999999a f3fb999999999999a/f3fb999999' +
    '999999a f3fb999999999999a f3fb999999999999a f3fb999999999999a f3fb' +
    '999999999999a f3fb999999999999a f3fb999999999999a f3fb999999999999' +
    'a f3fb999999999999a f3fb999999999999a|f3fb999999999999a',
    'sumprod|f3fb999999999999a f3fb999999999999a f3fb999999999999a f3fb' +
    '999999999999a f3fb999999999999a f3fb999999999999a f3fb999999999999' +
    'a f3fb999999999999a f3fb999999999999a f3fb999999999999a/fbfb999999' +
    '999999a fbfb999999999999a fbfb999999999999a fbfb999999999999a fbfb' +
    '999999999999a fbfb999999999999a fbfb999999999999a fbfb999999999999' +
    'a fbfb999999999999a fbfb999999999999a|fbfb999999999999a',
    'hypots|f4341c37937e08000 f3ff0000000000000 fc341c37937e08000|f4349' +
    '1f19451be383',
    'fsum|f4341c37937e08000 f3ff0000000000000 fc341c37937e08000|f3ff000' +
    '0000000000',
    'prod|f4341c37937e08000 f3ff0000000000000 fc341c37937e08000|fc693b8' +
    'b5b5056e17',
    'dist|f4341c37937e08000 f3ff0000000000000 fc341c37937e08000/fc04160' +
    'e6ac075fbc fdd5b88965045e086 f4040aaa669367664|f5d5b88965045e086',
    'dist|f4341c37937e08000 f3ff0000000000000 fc341c37937e08000/f3ff000' +
    '0000000000 fc341c37937e08000 f4341c37937e08000|f4355c17eaeffb6f9',
    'sumprod|f4341c37937e08000 f3ff0000000000000 fc341c37937e08000/fc04' +
    '160e6ac075fbc fdd5b88965045e086 f4040aaa669367664|fdd5b88965045e08' +
    '6',
    'sumprod|f4341c37937e08000 f3ff0000000000000 fc341c37937e08000/fc34' +
    '1c37937e08000 f3ff0000000000000 f4341c37937e08000|fc6a3b8b5b5056e1' +
    '7',
    'sumprod|f4341c37937e08000 f3ff0000000000000 fc341c37937e08000/fc34' +
    '1c37937e08000 fbff0000000000000 f4341c37937e08000|fc6a3b8b5b5056e1' +
    '7',
    'hypots|f7fefffffffffffff f7fefffffffffffff|f7ff0000000000000',
    'fsum|f7fefffffffffffff f7fefffffffffffff|!OverflowError:intermedia' +
    'te overflow in fsum',
    'prod|f7fefffffffffffff f7fefffffffffffff|f7ff0000000000000',
    'dist|f7fefffffffffffff f7fefffffffffffff/f39e95422e61e4da1 f3b25b7' +
    '6a14d93192|f7ff0000000000000',
    'dist|f7fefffffffffffff f7fefffffffffffff/f7fefffffffffffff f7fefff' +
    'ffffffffff|f0000000000000000',
    'sumprod|f7fefffffffffffff f7fefffffffffffff/f39e95422e61e4da1 f3b2' +
    '5b76a14d93192|f7b25b76baa1b5ff3',
    'sumprod|f7fefffffffffffff f7fefffffffffffff/f7fefffffffffffff f7fe' +
    'fffffffffffff|f7ff0000000000000',
    'sumprod|f7fefffffffffffff f7fefffffffffffff/fffefffffffffffff fffe' +
    'fffffffffffff|ffff0000000000000',
    'hypots|f4340000000000000 fbfe0000000000000 fbc90000000000000|f4340' +
    '000000000000',
    'fsum|f4340000000000000 fbfe0000000000000 fbc90000000000000|f433fff' +
    'ffffffffff',
    'prod|f4340000000000000 fbfe0000000000000 fbc90000000000000|f3fd000' +
    '0000000000',
    'dist|f4340000000000000 fbfe0000000000000 fbc90000000000000/f402961' +
    '48b4bd6568 fbdd345466ca97e64 fdcf6113477356d17|f5cf6113477356d17',
    'dist|f4340000000000000 fbfe0000000000000 fbc90000000000000/fbfe000' +
    '0000000000 fbc90000000000000 f4340000000000000|f4346a09e667f3bcd',
    'sumprod|f4340000000000000 fbfe0000000000000 fbc90000000000000/f402' +
    '96148b4bd6568 fbdd345466ca97e64 fdcf6113477356d17|f5996113477356d1' +
    '7',
    'sumprod|f4340000000000000 fbfe0000000000000 fbc90000000000000/fbc9' +
    '0000000000000 fbfe0000000000000 f4340000000000000|fbfe800000000000' +
    '0',
    'sumprod|f4340000000000000 fbfe0000000000000 fbc90000000000000/fc34' +
    '0000000000000 f3fe0000000000000 f3c90000000000000|fc69000000000000' +
    '0',
    'hypots|f6974e718d7d7625a f6974e718d7d7625a f6974e718d7d7625a|f6982' +
    '1a2f9c3d2c96',
    'fsum|f6974e718d7d7625a f6974e718d7d7625a f6974e718d7d7625a|f698f5a' +
    'a543c31387',
    'prod|f6974e718d7d7625a f6974e718d7d7625a f6974e718d7d7625a|f7ff000' +
    '0000000000',
    'dist|f6974e718d7d7625a f6974e718d7d7625a f6974e718d7d7625a/f401959' +
    'a0bd1c0a38 f4033cc28beae525e fc030eb12db2b11f4|f69821a2f9c3d2c96',
    'dist|f6974e718d7d7625a f6974e718d7d7625a f6974e718d7d7625a/f6974e7' +
    '18d7d7625a f6974e718d7d7625a f6974e718d7d7625a|f0000000000000000',
    'sumprod|f6974e718d7d7625a f6974e718d7d7625a f6974e718d7d7625a/f401' +
    '959a0bd1c0a38 f4033cc28beae525e fc030eb12db2b11f4|f69a814fa267df0f' +
    'd',
    'sumprod|f6974e718d7d7625a f6974e718d7d7625a f6974e718d7d7625a/f697' +
    '4e718d7d7625a f6974e718d7d7625a f6974e718d7d7625a|f7ff000000000000' +
    '0',
    'sumprod|f6974e718d7d7625a f6974e718d7d7625a f6974e718d7d7625a/fe97' +
    '4e718d7d7625a fe974e718d7d7625a fe974e718d7d7625a|ffff000000000000' +
    '0',
    'hypots|fc000000000000000 f0000000000000000 f4014000000000000|f4015' +
    '8a68a4a8d9f3',
    'fsum|fc000000000000000 f0000000000000000 f4014000000000000|f400800' +
    '0000000000',
    'prod|fc000000000000000 f0000000000000000 f4014000000000000|f800000' +
    '0000000000',
    'dist|fc000000000000000 f0000000000000000 f4014000000000000/f80d1b3' +
    'fcc256166a f412a701bc833fcc0 f4129b8c227daea5a|f41327161fee5a89d',
    'dist|fc000000000000000 f0000000000000000 f4014000000000000/f000000' +
    '0000000000 f4014000000000000 fc000000000000000|f4021a9dc8f6df104',
    'sumprod|fc000000000000000 f0000000000000000 f4014000000000000/f80d' +
    '1b3fcc256166a f412a701bc833fcc0 f4129b8c227daea5a|f4150137958e8d27' +
    '8',
    'sumprod|fc000000000000000 f0000000000000000 f4014000000000000/f401' +
    '4000000000000 f0000000000000000 fc000000000000000|fc03400000000000' +
    '0',
    'sumprod|fc000000000000000 f0000000000000000 f4014000000000000/f400' +
    '0000000000000 f8000000000000000 fc014000000000000|fc03d00000000000' +
    '0',
    'hypots|f3ff0000000000000 nan|nan',
    'fsum|f3ff0000000000000 nan|nan',
    'prod|f3ff0000000000000 nan|nan',
    'dist|f3ff0000000000000 nan/fc0325cddac5ff42b fc03b2dcde2fc6257|nan',
    'dist|f3ff0000000000000 nan/nan f3ff0000000000000|nan',
    'sumprod|f3ff0000000000000 nan/fc0325cddac5ff42b fc03b2dcde2fc6257|' +
    'nan',
    'sumprod|f3ff0000000000000 nan/nan f3ff0000000000000|nan',
    'sumprod|f3ff0000000000000 nan/fbff0000000000000 nan|nan',
    'hypots|f3ff5c1296de644a0 fc01ea867825644d0|f401f22f1435be83a',
    'fsum|f3ff5c1296de644a0 fc01ea867825644d0|fc019381d26dcb3a8',
    'prod|f3ff5c1296de644a0 fc01ea867825644d0|fc024d7934ee19131',
    'dist|f3ff5c1296de644a0 fc01ea867825644d0/f633274b271e7f178 fba6a41' +
    '7609471b4c|f633274b271e7f178',
    'dist|f3ff5c1296de644a0 fc01ea867825644d0/fc01ea867825644d0 f3ff5c1' +
    '296de644a0|f402986286f6065e4',
    'sumprod|f3ff5c1296de644a0 fc01ea867825644d0/f633274b271e7f178 fba6' +
    'a417609471b4c|f633917f9a7cc4af6',
    'sumprod|f3ff5c1296de644a0 fc01ea867825644d0/fc01ea867825644d0 f3ff' +
    '5c1296de644a0|fc034d7934ee19131',
    'sumprod|f3ff5c1296de644a0 fc01ea867825644d0/fbff5c1296de644a0 f401' +
    'ea867825644d0|fc04e4bd99a4c3463',
    'hypots|f4043c926a73a5dec f4041c775e57da36a|f404a99aa6e1c7ef0',
    'fsum|f4043c926a73a5dec f4041c775e57da36a|f4052c84e465c00ab',
    'prod|f4043c926a73a5dec f4041c775e57da36a|f4095fc60ad22e761',
    'dist|f4043c926a73a5dec f4041c775e57da36a/ffebb77dc1d638449 f40305e' +
    '700b2602a4|f7ebb77dc1d638449',
    'dist|f4043c926a73a5dec f4041c775e57da36a/f4041c775e57da36a f4043c9' +
    '26a73a5dec|f4016b3be7c08a50c',
    'sumprod|f4043c926a73a5dec f4041c775e57da36a/ffebb77dc1d638449 f403' +
    '05e700b2602a4|fff10fbd4bdecb120',
    'sumprod|f4043c926a73a5dec f4041c775e57da36a/f4041c775e57da36a f404' +
    '3c926a73a5dec|f40a5fc60ad22e761',
    'sumprod|f4043c926a73a5dec f4041c775e57da36a/fc043c926a73a5dec fc04' +
    '1c775e57da36a|fc0a61c96dc36f22e',
    'hypots|f4035fff3ea271080 fc036b91a829982d8|f403fa0c390706bfa',
    'fsum|f4035fff3ea271080 fc036b91a829982d8|fbfe724d30e4e4b00',
    'prod|f4035fff3ea271080 fc036b91a829982d8|fc07f3e7349b82822',
    'dist|f4035fff3ea271080 fc036b91a829982d8/f404026458d336ed0 f4104f7' +
    '8c27cecc98|f4104f841f144bfb3',
    'dist|f4035fff3ea271080 fc036b91a829982d8/fc036b91a829982d8 f4035ff' +
    'f3ea271080|f404f9fb493db1123',
    'sumprod|f4035fff3ea271080 fc036b91a829982d8/f404026458d336ed0 f410' +
    '4f78c27cecc98|fc14dc58e6f79e82f',
    'sumprod|f4035fff3ea271080 fc036b91a829982d8/fc036b91a829982d8 f403' +
    '5fff3ea271080|fc08f3e7349b82822',
    'sumprod|f4035fff3ea271080 fc036b91a829982d8/fc035fff3ea271080 f403' +
    '6b91a829982d8|fc08f42a290296052',
    'hypots|f4032cdc52a95439c fc0415feccddbb744|f4043c1624cf291c5',
    'fsum|f4032cdc52a95439c fc0415feccddbb744|fc02fe428e24455d8',
    'prod|f4032cdc52a95439c fc0415feccddbb744|fc0846b5d8cf6483f',
    'dist|f4032cdc52a95439c fc0415feccddbb744/f40386e17dfe84964 fc12156' +
    '8931d8215c|f41215643b22890c4',
    'dist|f4032cdc52a95439c fc0415feccddbb744/fc0415feccddbb744 f4032cd' +
    'c52a95439c|f4052ef152c7e42a4',
    'sumprod|f4032cdc52a95439c fc0415feccddbb744/f40386e17dfe84964 fc12' +
    '1568931d8215c|f4172d400e512851d',
    'sumprod|f4032cdc52a95439c fc0415feccddbb744/fc0415feccddbb744 f403' +
    '2cdc52a95439c|fc0946b5d8cf6483f',
    'sumprod|f4032cdc52a95439c fc0415feccddbb744/fc032cdc52a95439c f404' +
    '15feccddbb744|fc098646acc9c663f',
    'hypots|f3b7785ea5446d3a6 f38c3f021605cc205|f3b7785ea5446d3a6',
    'fsum|f3b7785ea5446d3a6 f38c3f021605cc205|f3b7785ea5446d624',
    'prod|f3b7785ea5446d3a6 f38c3f021605cc205|f344d501010e36cca',
    'dist|f3b7785ea5446d3a6 f38c3f021605cc205/fc0438088d69a257a f4036a8' +
    'ff39f19eb8|f40468deea15442b2',
    'dist|f3b7785ea5446d3a6 f38c3f021605cc205/f38c3f021605cc205 f3b7785' +
    'ea5446d3a6|f3b80a2231e23745b',
    'sumprod|f3b7785ea5446d3a6 f38c3f021605cc205/fc0438088d69a257a f403' +
    '6a8ff39f19eb8|fbbccabfec47fdab8',
    'sumprod|f3b7785ea5446d3a6 f38c3f021605cc205/f38c3f021605cc205 f3b7' +
    '785ea5446d3a6|f345d501010e36cca',
    'sumprod|f3b7785ea5446d3a6 f38c3f021605cc205/fbb7785ea5446d3a6 fb8c' +
    '3f021605cc205|fb7014ab143b64e68',
    'hypots|f449e957a9abb00f8 fd052ff9bacadb4d0|f5052ff9bacadb4d0',
    'fsum|f449e957a9abb00f8 fd052ff9bacadb4d0|fd052ff9bacadb4d0',
    'prod|f449e957a9abb00f8 fd052ff9bacadb4d0|fd5022860e91d8823',
    'dist|f449e957a9abb00f8 fd052ff9bacadb4d0/fc118dff4ce285cfa f4041ca' +
    '95fd5985e4|f5052ff9bacadb4d0',
    'dist|f449e957a9abb00f8 fd052ff9bacadb4d0/fd052ff9bacadb4d0 f449e95' +
    '7a9abb00f8|f505ade2e38037f33',
    'sumprod|f449e957a9abb00f8 fd052ff9bacadb4d0/fc118dff4ce285cfa f404' +
    '1ca95fd5985e4|fd0a520228e0a73a1',
    'sumprod|f449e957a9abb00f8 fd052ff9bacadb4d0/fd052ff9bacadb4d0 f449' +
    'e957a9abb00f8|fd5122860e91d8823',
    'sumprod|f449e957a9abb00f8 fd052ff9bacadb4d0/fc49e957a9abb00f8 f505' +
    '2ff9bacadb4d0|fe0b68f11bc91a0a5',
    'hypots|fb6ef586c2dac4217 fa5a662b1e728693f|f36ef586c2dac4217',
    'fsum|fb6ef586c2dac4217 fa5a662b1e728693f|fb6ef586c2dac4217',
    'prod|fb6ef586c2dac4217 fa5a662b1e728693f|f1ca5ed776e368c24',
    'dist|fb6ef586c2dac4217 fa5a662b1e728693f/fc040da2f98bcfc3e fbbba01' +
    '4cedac4da9|f4040da2f98bcfc3e',
    'dist|fb6ef586c2dac4217 fa5a662b1e728693f/fa5a662b1e728693f fb6ef58' +
    '6c2dac4217|f36f62a1fa547668f',
    'sumprod|fb6ef586c2dac4217 fa5a662b1e728693f/fc040da2f98bcfc3e fbbb' +
    'a014cedac4da9|f374081ef17494a0c',
    'sumprod|fb6ef586c2dac4217 fa5a662b1e728693f/fa5a662b1e728693f fb6e' +
    'f586c2dac4217|f1cb5ed776e368c24',
    'sumprod|fb6ef586c2dac4217 fa5a662b1e728693f/f36ef586c2dac4217 f25a' +
    '662b1e728693f|fadeeb445ece6a804',
    'hypots|fc696336d0ad938c7 fccf3570abeed698d|f4cf3570abeed698d',
    'fsum|fc696336d0ad938c7 fccf3570abeed698d|fccf3570abeed698d',
    'prod|fc696336d0ad938c7 fccf3570abeed698d|f539ad5d806dd326e',
    'dist|fc696336d0ad938c7 fccf3570abeed698d/f61c6fba68ebaf514 ff2a5d5' +
    '2f1178d307|f72a5d52f1178d307',
    'dist|fc696336d0ad938c7 fccf3570abeed698d/fccf3570abeed698d fc69633' +
    '6d0ad938c7|f4cfb59d4a96a8459',
    'sumprod|fc696336d0ad938c7 fccf3570abeed698d/f61c6fba68ebaf514 ff2a' +
    '5d52f1178d307|f7faa63edbe736b3f',
    'sumprod|fc696336d0ad938c7 fccf3570abeed698d/fccf3570abeed698d fc69' +
    '6336d0ad938c7|f53aad5d806dd326e',
    'sumprod|fc696336d0ad938c7 fccf3570abeed698d/f4696336d0ad938c7 f4cf' +
    '3570abeed698d|fd9f760930a57681a',
    'hypots|f3fb2beaab4ae43cb f39f158e89ba4bca6|f3fb2beaab4ae43cb',
    'fsum|f3fb2beaab4ae43cb f39f158e89ba4bca6|f3fb2beaab4ae43cb',
    'prod|f3fb2beaab4ae43cb f39f158e89ba4bca6|f39b452be8dde376a',
    'dist|f3fb2beaab4ae43cb f39f158e89ba4bca6/fc123c9bb02e6f6a1 fc331e4' +
    '487b3f7400|f4331e4487b3f7400',
    'dist|f3fb2beaab4ae43cb f39f158e89ba4bca6/f39f158e89ba4bca6 f3fb2be' +
    'aab4ae43cb|f3fba8256f668b3cf',
    'sumprod|f3fb2beaab4ae43cb f39f158e89ba4bca6/fc123c9bb02e6f6a1 fc33' +
    '1e4487b3f7400|fc0e72ec10ede4886',
    'sumprod|f3fb2beaab4ae43cb f39f158e89ba4bca6/f39f158e89ba4bca6 f3fb' +
    '2beaab4ae43cb|f39c452be8dde376a',
    'sumprod|f3fb2beaab4ae43cb f39f158e89ba4bca6/fbfb2beaab4ae43cb fb9f' +
    '158e89ba4bca6|fbf75f5e033e88ac2',
    'hypots|f3a4583e4307c2306 fbb6abfc1f41a9eaf|f3b6abfc1f41b2921',
    'fsum|f3a4583e4307c2306 fbb6abfc1f41a9eaf|fbb6abfbc93219290',
    'prod|f3a4583e4307c2306 fbb6abfc1f41a9eaf|fb5c1fc1708fe179f',
    'dist|f3a4583e4307c2306 fbb6abfc1f41a9eaf/f4127d638dfc88516 f40277c' +
    '7746bc84e4|f4127d638dfd4171a',
    'dist|f3a4583e4307c2306 fbb6abfc1f41a9eaf/fbb6abfc1f41a9eaf f3a4583' +
    'e4307c2306|f3b72ea1c57bcc250',
    'sumprod|f3a4583e4307c2306 fbb6abfc1f41a9eaf/f4127d638dfc88516 f402' +
    '77c7746bc84e4|fbb9f4052336d57b6',
    'sumprod|f3a4583e4307c2306 fbb6abfc1f41a9eaf/fbb6abfc1f41a9eaf f3a4' +
    '583e4307c2306|fb5d1fc1708fe179f',
    'sumprod|f3a4583e4307c2306 fbb6abfc1f41a9eaf/fba4583e4307c2306 f3b6' +
    'abfc1f41a9eaf|fb6e65c184495b6de',
    'hypots|f3cf51ae52ee4356a fbdca3c6e6b0b7873|f3dca3c6e6d2ac064',
    'fsum|f3cf51ae52ee4356a fbdca3c6e6b0b7873|fbdca3bc593e20151',
    'prod|f3cf51ae52ee4356a fbdca3c6e6b0b7873|fbad14db576dea77f',
    'dist|f3cf51ae52ee4356a fbdca3c6e6b0b7873/f404029f8117428c4 f3f375a' +
    '6fa12cf446|f404029f811786073',
    'dist|f3cf51ae52ee4356a fbdca3c6e6b0b7873/fbdca3c6e6b0b7873 f3cf51a' +
    'e52ee4356a|f3dd28db3537d51e9',
    'sumprod|f3cf51ae52ee4356a fbdca3c6e6b0b7873/f404029f8117428c4 f3f3' +
    '75a6fa12cf446|f3d42ed8eb6ea5a28',
    'sumprod|f3cf51ae52ee4356a fbdca3c6e6b0b7873/fbdca3c6e6b0b7873 f3cf' +
    '51ae52ee4356a|fbae14db576dea77f',
    'sumprod|f3cf51ae52ee4356a fbdca3c6e6b0b7873/fbcf51ae52ee4356a f3dc' +
    'a3c6e6b0b7873|fbba582a590fbe8ee',
    'hypots|fbb1d0ccc18389891 f3eaf5fb2e5ec96df|f3eaf5fb2e5ec96df',
    'fsum|fbb1d0ccc18389891 f3eaf5fb2e5ec96df|f3eaf5fb2e5ec96df',
    'prod|fbb1d0ccc18389891 f3eaf5fb2e5ec96df|fb9dc7b461d485e71',
    'dist|fbb1d0ccc18389891 f3eaf5fb2e5ec96df/f40c817c0eabf15c0 f412c70' +
    '3b5fa4433c|f412c70dea7fa3fa1',
    'dist|fbb1d0ccc18389891 f3eaf5fb2e5ec96df/f3eaf5fb2e5ec96df fbb1d0c' +
    'cc18389891|f3eb62f44c9915e98',
    'sumprod|fbb1d0ccc18389891 f3eaf5fb2e5ec96df/f40c817c0eabf15c0 f412' +
    'c703b5fa4433c|f3febe1c5b18abf7a',
    'sumprod|fbb1d0ccc18389891 f3eaf5fb2e5ec96df/f3eaf5fb2e5ec96df fbb1' +
    'd0ccc18389891|fb9ec7b461d485e71',
    'sumprod|fbb1d0ccc18389891 f3eaf5fb2e5ec96df/f3b1d0ccc18389891 fbea' +
    'f5fb2e5ec96df|fbd6ec288cf97b56c',
    'hypots|f40f157a4a7be8130 f412da9022a5d4480|f412dbd42fb7e6550',
    'fsum|f40f157a4a7be8130 f412da9022a5d4480|f412fd3f6bf5514a6',
    'prod|f40f157a4a7be8130 f412da9022a5d4480|f42301305420a699c',
    'dist|f40f157a4a7be8130 f412da9022a5d4480/f3e062da1219204d9 f4001e7' +
    'b4d58a33e0|f412dbd3e849d97cc',
    'dist|f40f157a4a7be8130 f412da9022a5d4480/f412da9022a5d4480 f40f157' +
    'a4a7be8130|f413370a7b112e7db',
    'sumprod|f40f157a4a7be8130 f412da9022a5d4480/f3e062da1219204d9 f400' +
    '1e7b4d58a33e0|f4140988ccabe1bef',
    'sumprod|f40f157a4a7be8130 f412da9022a5d4480/f412da9022a5d4480 f40f' +
    '157a4a7be8130|f42401305420a699c',
    'sumprod|f40f157a4a7be8130 f412da9022a5d4480/fc0f157a4a7be8130 fc12' +
    'da9022a5d4480|fc26ba368c79c11cf',
    'hypots|f411880858dfa56bc fc1093bb984959cbc|f411b8f3fc1d951eb',
    'fsum|f411880858dfa56bc fc1093bb984959cbc|f4107c551975f10bc',
    'prod|f411880858dfa56bc fc1093bb984959cbc|fc233522359b22b7c',
    'dist|f411880858dfa56bc fc1093bb984959cbc/f404136e57c7043fa f4013d6' +
    '068b8dc800|f411b8ece6722b842',
    'dist|f411880858dfa56bc fc1093bb984959cbc/fc1093bb984959cbc f411880' +
    '858dfa56bc|f412a3f333faabee4',
    'sumprod|f411880858dfa56bc fc1093bb984959cbc/f404136e57c7043fa f401' +
    '3d6068b8dc800|f41686817c08cefc2',
    'sumprod|f411880858dfa56bc fc1093bb984959cbc/fc1093bb984959cbc f411' +
    '880858dfa56bc|fc243522359b22b7c',
    'sumprod|f411880858dfa56bc fc1093bb984959cbc/fc11880858dfa56bc f410' +
    '93bb984959cbc|fc247bc3cd9724866',
    'hypots|f410e194852b34b88 fc10a7b9494dd6888|f41140b9eae2c1ae6',
    'fsum|f410e194852b34b88 fc10a7b9494dd6888|f40dced9deeaf1800',
    'prod|f410e194852b34b88 fc10a7b9494dd6888|fc228e8c7b2233c72',
    'dist|f410e194852b34b88 fc10a7b9494dd6888/fc126b8fa7b84816c fbf605d' +
    'f6dd2b1cb8|f412ef69f73893c29',
    'dist|f410e194852b34b88 fc10a7b9494dd6888/fc10a7b9494dd6888 f410e19' +
    '4852b34b88|f4124012c21fbbfaa',
    'sumprod|f410e194852b34b88 fc10a7b9494dd6888/fc126b8fa7b84816c fbf6' +
    '05df6dd2b1cb8|fc2455f5eb190e820',
    'sumprod|f410e194852b34b88 fc10a7b9494dd6888/fc10a7b9494dd6888 f410' +
    'e194852b34b88|fc238e8c7b2233c72',
    'sumprod|f410e194852b34b88 fc10a7b9494dd6888/fc10e194852b34b88 f410' +
    'a7b9494dd6888|fc2391d1523c37733',
    'hypots|f411039ac60e2f65c f4126a33a6c150190|f41280c20f2ad3f87',
    'fsum|f411039ac60e2f65c f4126a33a6c150190|f412ec0109c867cbe',
    'prod|f411039ac60e2f65c f4126a33a6c150190|f4246f4d3cffe92f9',
    'dist|f411039ac60e2f65c f4126a33a6c150190/f40301915895339c0 fc03422' +
    'dd5ed38d3b|f41280c3bff930a50',
    'dist|f411039ac60e2f65c f4126a33a6c150190/f4126a33a6c150190 f411039' +
    'ac60e2f65c|f41248a99887f48f6',
    'sumprod|f411039ac60e2f65c f4126a33a6c150190/f40301915895339c0 fc03' +
    '422dd5ed38d3b|fc16453ceed69c227',
    'sumprod|f411039ac60e2f65c f4126a33a6c150190/f4126a33a6c150190 f411' +
    '039ac60e2f65c|f4256f4d3cffe92f9',
    'sumprod|f411039ac60e2f65c f4126a33a6c150190/fc11039ac60e2f65c fc12' +
    '6a33a6c150190|fc262123604dbcdc5',
    'hypots|f404184cc0fc395f0 fc0375e11eeda880c fc04100b79f036550|f404b' +
    '109ffaf50a8a',
    'fsum|f404184cc0fc395f0 fc0375e11eeda880c fc04100b79f036550|fc03655' +
    'e90d5a26cc',
    'prod|f404184cc0fc395f0 fc0375e11eeda880c fc04100b79f036550|f40db30' +
    '691b5b890d',
    'dist|f404184cc0fc395f0 fc0375e11eeda880c fc04100b79f036550/fc03ade' +
    '130144f99b ff7900c4031f396e8 f97426f080f9e6d3f|f77900c4031f396e8',
    'dist|f404184cc0fc395f0 fc0375e11eeda880c fc04100b79f036550/fc0375e' +
    '11eeda880c fc04100b79f036550 f404184cc0fc395f0|f4056c39acc5878e0',
    'sumprod|f404184cc0fc395f0 fc0375e11eeda880c fc04100b79f036550/fc03' +
    'ade130144f99b ff7900c4031f396e8 f97426f080f9e6d3f|f77d76ff63d893f5' +
    'd',
    'sumprod|f404184cc0fc395f0 fc0375e11eeda880c fc04100b79f036550/fc04' +
    '100b79f036550 fc0375e11eeda880c f404184cc0fc395f0|fc09cb39c9312948' +
    '2',
    'sumprod|f404184cc0fc395f0 fc0375e11eeda880c fc04100b79f036550/fc04' +
    '184cc0fc395f0 f40375e11eeda880c f404100b79f036550|fc0a6e4169a98446' +
    '7',
    'hypots|fc031dc4417710ef2 fc0229c20798c9748 fc0415f1d928e9a82|f4044' +
    '1436b5f2529c',
    'fsum|fc031dc4417710ef2 fc0229c20798c9748 fc0415f1d928e9a82|fc04ef4' +
    '47bcaa47cd',
    'prod|fc031dc4417710ef2 fc0229c20798c9748 fc0415f1d928e9a82|fc0b68d' +
    'f43857b3fb',
    'dist|fc031dc4417710ef2 fc0229c20798c9748 fc0415f1d928e9a82/fc819a8' +
    '4f4f2b3c42 f403a4a055c648ec4 fc1251b185e9acf59|f4819a84f4f2b3c42',
    'dist|fc031dc4417710ef2 fc0229c20798c9748 fc0415f1d928e9a82/fc0229c' +
    '20798c9748 fc0415f1d928e9a82 fc031dc4417710ef2|f403fb4f057ae7402',
    'sumprod|fc031dc4417710ef2 fc0229c20798c9748 fc0415f1d928e9a82/fc81' +
    '9a84f4f2b3c42 f403a4a055c648ec4 fc1251b185e9acf59|f485ca40bb786d1a' +
    '4',
    'sumprod|fc031dc4417710ef2 fc0229c20798c9748 fc0415f1d928e9a82/fc04' +
    '15f1d928e9a82 fc0229c20798c9748 fc031dc4417710ef2|f4094be88f8b7dd8' +
    'e',
    'sumprod|fc031dc4417710ef2 fc0229c20798c9748 fc0415f1d928e9a82/f403' +
    '1dc4417710ef2 f40229c20798c9748 f40415f1d928e9a82|fc09932a2505fc08' +
    'e',
    'hypots|f403143ed6785bd78 f403aac75e13dc9fc f403aeeadd5422380|f4044' +
    'd383f67a168f',
    'fsum|f403143ed6785bd78 f403aac75e13dc9fc f403aeeadd5422380|f4051b7' +
    'c447816abd',
    'prod|f403143ed6785bd78 f403aac75e13dc9fc f403aeeadd5422380|f40c839' +
    '938a530ee8',
    'dist|f403143ed6785bd78 f403aac75e13dc9fc f403aeeadd5422380/f41088b' +
    '086334a1e0 fbfeda853ebfe1200 f401a93d845b43df8|f41088a7e49c36ccf',
    'dist|f403143ed6785bd78 f403aac75e13dc9fc f403aeeadd5422380/f403aac' +
    '75e13dc9fc f403aeeadd5422380 f403143ed6785bd78|f402afbe980f28ebd',
    'sumprod|f403143ed6785bd78 f403aac75e13dc9fc f403aeeadd5422380/f410' +
    '88b086334a1e0 fbfeda853ebfe1200 f401a93d845b43df8|f414a7c3863e16ef' +
    '7',
    'sumprod|f403143ed6785bd78 f403aac75e13dc9fc f403aeeadd5422380/f403' +
    'aeeadd5422380 f403aac75e13dc9fc f403143ed6785bd78|f4099a5e8658fe6a' +
    '5',
    'sumprod|f403143ed6785bd78 f403aac75e13dc9fc f403aeeadd5422380/fc03' +
    '143ed6785bd78 fc03aac75e13dc9fc fc03aeeadd5422380|fc09b1bb614f66f5' +
    'c',
    'hypots|f4034d798804edbc0 f401c56e760ffbd08 f3ff465dfe9ffc7c0|f4036' +
    '0ce1ee5c2fb5',
    'fsum|f4034d798804edbc0 f401c56e760ffbd08 f3ff465dfe9ffc7c0|f403d33' +
    'b0572ec77e',
    'prod|f4034d798804edbc0 f401c56e760ffbd08 f3ff465dfe9ffc7c0|f406788' +
    '15e24e5929',
    'dist|f4034d798804edbc0 f401c56e760ffbd08 f3ff465dfe9ffc7c0/fc02da6' +
    'd9d11e6d4c f41297721951fb316 f3be8c63cce3e2a9a|f412977136a100e36',
    'dist|f4034d798804edbc0 f401c56e760ffbd08 f3ff465dfe9ffc7c0/f401c56' +
    'e760ffbd08 f3ff465dfe9ffc7c0 f4034d798804edbc0|f40389d713166f71b',
    'sumprod|f4034d798804edbc0 f401c56e760ffbd08 f3ff465dfe9ffc7c0/fc02' +
    'da6d9d11e6d4c f41297721951fb316 f3be8c63cce3e2a9a|f41568d186dadf08' +
    '6',
    'sumprod|f4034d798804edbc0 f401c56e760ffbd08 f3ff465dfe9ffc7c0/f3ff' +
    '465dfe9ffc7c0 f401c56e760ffbd08 f4034d798804edbc0|f4059d59a16565c6' +
    '7',
    'sumprod|f4034d798804edbc0 f401c56e760ffbd08 f3ff465dfe9ffc7c0/fc03' +
    '4d798804edbc0 fc01c56e760ffbd08 fbff465dfe9ffc7c0|fc07e6377aed95b3' +
    '9',
    'hypots|fc473d087d55967f1 f5590e4a7b513229e f20b7467c247ec4dc|f5590' +
    'e4a7b513229e',
    'fsum|fc473d087d55967f1 f5590e4a7b513229e f20b7467c247ec4dc|f5590e4' +
    'a7b513229e',
    'prod|fc473d087d55967f1 f5590e4a7b513229e f20b7467c247ec4dc|fbade6e' +
    'faf12a30a8',
    'dist|fc473d087d55967f1 f5590e4a7b513229e f20b7467c247ec4dc/fc12a6b' +
    '2392030634 fea213e97970d4e34 fb9a6b004acf31b2a|f6a213e97970d4e34',
    'dist|fc473d087d55967f1 f5590e4a7b513229e f20b7467c247ec4dc/f5590e4' +
    'a7b513229e f20b7467c247ec4dc fc473d087d55967f1|f5597e3fc643d2e49',
    'sumprod|fc473d087d55967f1 f5590e4a7b513229e f20b7467c247ec4dc/fc12' +
    'a6b2392030634 fea213e97970d4e34 fb9a6b004acf31b2a|fffc2350847acb6e' +
    '9',
    'sumprod|fc473d087d55967f1 f5590e4a7b513229e f20b7467c247ec4dc/f20b' +
    '7467c247ec4dc f5590e4a7b513229e fc473d087d55967f1|f6b31d6131cacc28' +
    '7',
    'sumprod|fc473d087d55967f1 f5590e4a7b513229e f20b7467c247ec4dc/f447' +
    '3d087d55967f1 fd590e4a7b513229e fa0b7467c247ec4dc|feb31d6131cacc28' +
    '7',
    'hypots|f0480c588eb5735b5 f7f93c22aebd13289 fd1d6629600eef0e0|f7f93' +
    'c22aebd13289',
    'fsum|f0480c588eb5735b5 f7f93c22aebd13289 fd1d6629600eef0e0|f7f93c2' +
    '2aebd13289',
    'prod|f0480c588eb5735b5 f7f93c22aebd13289 fd1d6629600eef0e0|fd60cfa' +
    '0243c2a909',
    'dist|f0480c588eb5735b5 f7f93c22aebd13289 fd1d6629600eef0e0/f40fa3c' +
    'f0811f2170 f5e074b88d3ac3ffc fbc1f9e4d727b7b0d|f7f93c22aebd13289',
    'dist|f0480c588eb5735b5 f7f93c22aebd13289 fd1d6629600eef0e0/f7f93c2' +
    '2aebd13289 fd1d6629600eef0e0 f0480c588eb5735b5|f7f9bf1544d709ad4',
    'sumprod|f0480c588eb5735b5 f7f93c22aebd13289 fd1d6629600eef0e0/f40f' +
    'a3cf0811f2170 f5e074b88d3ac3ffc fbc1f9e4d727b7b0d|f7ff000000000000' +
    '0',
    'sumprod|f0480c588eb5735b5 f7f93c22aebd13289 fd1d6629600eef0e0/fd1d' +
    '6629600eef0e0 f7f93c22aebd13289 f0480c588eb5735b5|f7ff000000000000' +
    '0',
    'sumprod|f0480c588eb5735b5 f7f93c22aebd13289 fd1d6629600eef0e0/f848' +
    '0c588eb5735b5 fff93c22aebd13289 f51d6629600eef0e0|ffff000000000000' +
    '0',
    'hypots|fca80c95018d143ed f06143147641b3552 f66c6e468cdc272a9|f66c6' +
    'e468cdc272a9',
    'fsum|fca80c95018d143ed f06143147641b3552 f66c6e468cdc272a9|f66c6e4' +
    '68cdc272a9',
    'prod|fca80c95018d143ed f06143147641b3552 f66c6e468cdc272a9|fb77e4f' +
    '85c24d4a3c',
    'dist|fca80c95018d143ed f06143147641b3552 f66c6e468cdc272a9/fb9a995' +
    '114df28e84 fd921c1cec91f68c6 fc11292f566e40088|f66c6e468cdc272a9',
    'dist|fca80c95018d143ed f06143147641b3552 f66c6e468cdc272a9/f061431' +
    '47641b3552 f66c6e468cdc272a9 fca80c95018d143ed|f66d02fef6a930659',
    'sumprod|fca80c95018d143ed f06143147641b3552 f66c6e468cdc272a9/fb9a' +
    '995114df28e84 fd921c1cec91f68c6 fc11292f566e40088|fe7ea9339408b71b' +
    'e',
    'sumprod|fca80c95018d143ed f06143147641b3552 f66c6e468cdc272a9/f66c' +
    '6e468cdc272a9 f06143147641b3552 fca80c95018d143ed|ff1680470cbe9583' +
    '3',
    'sumprod|fca80c95018d143ed f06143147641b3552 f66c6e468cdc272a9/f4a8' +
    '0c95018d143ed f86143147641b3552 fe6c6e468cdc272a9|ffff000000000000' +
    '0',
    'hypots|ff799c5ca97156e99 fc344f8d6ab3c4ec0 f055098cd5a45b4ff|f7799' +
    'c5ca97156e99',
    'fsum|ff799c5ca97156e99 fc344f8d6ab3c4ec0 f055098cd5a45b4ff|ff799c5' +
    'ca97156e99',
    'prod|ff799c5ca97156e99 fc344f8d6ab3c4ec0 f055098cd5a45b4ff|f405185' +
    '577ddd5415',
    'dist|ff799c5ca97156e99 fc344f8d6ab3c4ec0 f055098cd5a45b4ff/f3ff182' +
    '1874a6d180 f766a0a10f7394217 fc0348692076891c4|f7799c5ca9715a337',
    'dist|ff799c5ca97156e99 fc344f8d6ab3c4ec0 f055098cd5a45b4ff/fc344f8' +
    'd6ab3c4ec0 f055098cd5a45b4ff ff799c5ca97156e99|f77a23957cff76013',
    'sumprod|ff799c5ca97156e99 fc344f8d6ab3c4ec0 f055098cd5a45b4ff/f3ff' +
    '1821874a6d180 f766a0a10f7394217 fc0348692076891c4|ff9c110c74cab9e7' +
    '2',
    'sumprod|ff799c5ca97156e99 fc344f8d6ab3c4ec0 f055098cd5a45b4ff/f055' +
    '098cd5a45b4ff fc344f8d6ab3c4ec0 ff799c5ca97156e99|f469b7d36b6133e1' +
    'f',
    'sumprod|ff799c5ca97156e99 fc344f8d6ab3c4ec0 f055098cd5a45b4ff/f779' +
    '9c5ca97156e99 f4344f8d6ab3c4ec0 f855098cd5a45b4ff|ffff000000000000' +
    '0',
    'hypots|f3d3acabee3083ddf f3d68849b4ea7ab78 fbb22ccad61b7b4f1|f3d68' +
    'bee3c9454658',
    'fsum|f3d3acabee3083ddf f3d68849b4ea7ab78 fbb22ccad61b7b4f1|f3d6bdd' +
    'f32b078669',
    'prod|f3d3acabee3083ddf f3d68849b4ea7ab78 fbb22ccad61b7b4f1|fb5e81e' +
    '90faa729c9',
    'dist|f3d3acabee3083ddf f3d68849b4ea7ab78 fbb22ccad61b7b4f1/fc12de8' +
    'da29b0ac0a f400a6d0c9837bd60 f41287913342d4a18|f413352adf0c8bc21',
    'dist|f3d3acabee3083ddf f3d68849b4ea7ab78 fbb22ccad61b7b4f1/f3d6884' +
    '9b4ea7ab78 fbb22ccad61b7b4f1 f3d3acabee3083ddf|f3d70484f73f1d8ea',
    'sumprod|f3d3acabee3083ddf f3d68849b4ea7ab78 fbb22ccad61b7b4f1/fc12' +
    'de8da29b0ac0a f400a6d0c9837bd60 f41287913342d4a18|fbe790a890f39aff' +
    '5',
    'sumprod|f3d3acabee3083ddf f3d68849b4ea7ab78 fbb22ccad61b7b4f1/fbb2' +
    '2ccad61b7b4f1 f3d68849b4ea7ab78 f3d3acabee3083ddf|f3ae2c90e7a35ec3' +
    'f',
    'sumprod|f3d3acabee3083ddf f3d68849b4ea7ab78 fbb22ccad61b7b4f1/fbd3' +
    'acabee3083ddf fbd68849b4ea7ab78 f3b22ccad61b7b4f1|fbae322c8653374a' +
    '0',
    'hypots|f3f1b8598a4265852 f39a5d8aa170f1e9a f3e01e915645fff7e|f3f1b' +
    '8598a427cd4d',
    'fsum|f3f1b8598a4265852 f39a5d8aa170f1e9a f3e01e915645fff7e|f3f1b85' +
    'a198b10a82',
    'prod|f3f1b8598a4265852 f39a5d8aa170f1e9a f3e01e915645fff7e|f36e508' +
    '5b7bfff149',
    'dist|f3f1b8598a4265852 f39a5d8aa170f1e9a f3e01e915645fff7e/f3c072c' +
    '8526aab181 fbc79d21c81719852 fb62bb4a5ff43af3f|f3f1b8598a427cd41',
    'dist|f3f1b8598a4265852 f39a5d8aa170f1e9a f3e01e915645fff7e/f39a5d8' +
    'aa170f1e9a f3e01e915645fff7e f3f1b8598a4265852|f3f2375f9fd4f9ee0',
    'sumprod|f3f1b8598a4265852 f39a5d8aa170f1e9a f3e01e915645fff7e/f3c0' +
    '72c8526aab181 fbc79d21c81719852 fb62bb4a5ff43af3f|f3b33ee4fec61221' +
    'b',
    'sumprod|f3f1b8598a4265852 f39a5d8aa170f1e9a f3e01e915645fff7e/f3e0' +
    '1e915645fff7e f39a5d8aa170f1e9a f3f1b8598a4265852|f3d3ecee0793f9e6' +
    '6',
    'sumprod|f3f1b8598a4265852 f39a5d8aa170f1e9a f3e01e915645fff7e/fbf1' +
    'b8598a4265852 fb9a5d8aa170f1e9a fbe01e915645fff7e|fbe47ab9f54afd01' +
    '1',
    'hypots|f3af2253a4308655b f3f7f912c2eeadaac fbaf935a08b237905|f3f7f' +
    '912c2eeadaac',
    'fsum|f3af2253a4308655b f3f7f912c2eeadaac fbaf935a08b237905|f3f7f91' +
    '2c2eeadaac',
    'prod|f3af2253a4308655b f3f7f912c2eeadaac fbaf935a08b237905|fb58c33' +
    'f829bd6f4e',
    'dist|f3af2253a4308655b f3f7f912c2eeadaac fbaf935a08b237905/f40405d' +
    '7721340168 fc02e064cbf55b83a fc042acd76c23d861|f4049f11b7faec66a',
    'dist|f3af2253a4308655b f3f7f912c2eeadaac fbaf935a08b237905/f3f7f91' +
    '2c2eeadaac fbaf935a08b237905 f3af2253a4308655b|f3f8652407f12743e',
    'sumprod|f3af2253a4308655b f3f7f912c2eeadaac fbaf935a08b237905/f404' +
    '05d7721340168 fc02e064cbf55b83a fc042acd76c23d861|fbfbd9e5059ccf78' +
    '9',
    'sumprod|f3af2253a4308655b f3f7f912c2eeadaac fbaf935a08b237905/fbaf' +
    '935a08b237905 f3f7f912c2eeadaac f3af2253a4308655b|f3f0f23d8338d395' +
    '6',
    'sumprod|f3af2253a4308655b f3f7f912c2eeadaac fbaf935a08b237905/fbaf' +
    '2253a4308655b fbf7f912c2eeadaac f3af935a08b237905|fbf0f23d8338d395' +
    '6',
    'hypots|f3d1930580560ea5f f3a902352485a3504 f3cc1eda459e16e20|f3d19' +
    '31f04ee598ea',
    'fsum|f3d1930580560ea5f f3a902352485a3504 f3cc1eda459e16e20|f3d19bf' +
    'c5283005f3',
    'prod|f3d1930580560ea5f f3a902352485a3504 f3cc1eda459e16e20|f348c77' +
    'cb40d1dec7',
    'dist|f3d1930580560ea5f f3a902352485a3504 f3cc1eda459e16e20/f411aef' +
    '65cbc12310 f6fea6c0adeb0277d fc042121cbd5cf0ef|f6fea6c0adeb0277d',
    'dist|f3d1930580560ea5f f3a902352485a3504 f3cc1eda459e16e20/f3a9023' +
    '52485a3504 f3cc1eda459e16e20 f3d1930580560ea5f|f3d219dd06b4e1adc',
    'sumprod|f3d1930580560ea5f f3a902352485a3504 f3cc1eda459e16e20/f411' +
    'aef65cbc12310 f6fea6c0adeb0277d fc042121cbd5cf0ef|f6a8aa65f17aa264' +
    'e',
    'sumprod|f3d1930580560ea5f f3a902352485a3504 f3cc1eda459e16e20/f3cc' +
    '1eda459e16e20 f3a902352485a3504 f3d1930580560ea5f|f39fc397c5a8caa8' +
    '8',
    'sumprod|f3d1930580560ea5f f3a902352485a3504 f3cc1eda459e16e20/fbd1' +
    '930580560ea5f fba902352485a3504 fbcc1eda459e16e20|fba43d6556a44fe4' +
    '8',
    'hypots|fc12366063877a64a fc128588abe3dc873 f4129a075afc67a1a|f4134' +
    '290bee787abf',
    'fsum|fc12366063877a64a fc128588abe3dc873 f4129a075afc67a1a|fc1221e' +
    '1b46eef4a3',
    'prod|fc12366063877a64a fc128588abe3dc873 f4129a075afc67a1a|f4397a3' +
    '6f93204501',
    'dist|fc12366063877a64a fc128588abe3dc873 f4129a075afc67a1a/fc03505' +
    'e350b201d0 f3970a7614e374d71 fc12b0ec0ca9cc8a4|f413e98c59307e1d9',
    'dist|fc12366063877a64a fc128588abe3dc873 f4129a075afc67a1a/fc12858' +
    '8abe3dc873 f4129a075afc67a1a fc12366063877a64a|f4140dc9299ede139',
    'sumprod|fc12366063877a64a fc128588abe3dc873 f4129a075afc67a1a/fc03' +
    '505e350b201d0 f3970a7614e374d71 fc12b0ec0ca9cc8a4|fc265ab1a67c54cf' +
    '7',
    'sumprod|fc12366063877a64a fc128588abe3dc873 f4129a075afc67a1a/f412' +
    '9a075afc67a1a fc128588abe3dc873 fc12366063877a64a|fc259185f159a2c4' +
    '5',
    'sumprod|fc12366063877a64a fc128588abe3dc873 f4129a075afc67a1a/f412' +
    '366063877a64a f4128588abe3dc873 fc129a075afc67a1a|fc2796707215c421' +
    'b',
    'hypots|f412e0d51538d6b16 fc10b280613d6a8f8 fc11d9054ad65244f|f4131' +
    '16018062da5d',
    'fsum|f412e0d51538d6b16 fc10b280613d6a8f8 fc11d9054ad65244f|f4110f6' +
    '4aefca5d61',
    'prod|f412e0d51538d6b16 fc10b280613d6a8f8 fc11d9054ad65244f|f43778f' +
    'c663a65b58',
    'dist|f412e0d51538d6b16 fc10b280613d6a8f8 fc11d9054ad65244f/f402fa4' +
    'bacf509c18 f411d8a7c93218b68 fbdf379e79584c987|f4133ea377b0cb675',
    'dist|f412e0d51538d6b16 fc10b280613d6a8f8 fc11d9054ad65244f/fc10b28' +
    '0613d6a8f8 fc11d9054ad65244f f412e0d51538d6b16|f413d49d20eaee3f6',
    'sumprod|f412e0d51538d6b16 fc10b280613d6a8f8 fc11d9054ad65244f/f402' +
    'fa4bacf509c18 f411d8a7c93218b68 fbdf379e79584c987|fc23910de1750287' +
    '2',
    'sumprod|f412e0d51538d6b16 fc10b280613d6a8f8 fc11d9054ad65244f/fc11' +
    'd9054ad65244f fc10b280613d6a8f8 f412e0d51538d6b16|fc26a52e16271ccb' +
    'a',
    'sumprod|f412e0d51538d6b16 fc10b280613d6a8f8 fc11d9054ad65244f/fc12' +
    'e0d51538d6b16 f410b280613d6a8f8 f411d9054ad65244f|fc2723ee174f343f' +
    '0',
    'hypots|fc12b4f011f5edfaa fc12b900e6f4f2b75 fc1171ae772706430|f4134' +
    '3de7eb9935b2',
    'fsum|fc12b4f011f5edfaa fc12b900e6f4f2b75 fc1171ae772706430|fc1409b' +
    '20d1f98f4e',
    'prod|fc12b4f011f5edfaa fc12b900e6f4f2b75 fc1171ae772706430|fc390fb' +
    'cc7d2ebb3e',
    'dist|fc12b4f011f5edfaa fc12b900e6f4f2b75 fc1171ae772706430/fbb4546' +
    '556310a241 f402d99b808b58124 fc016870e1c6307c0|f41343df063c7fb53',
    'dist|fc12b4f011f5edfaa fc12b900e6f4f2b75 fc1171ae772706430/fc12b90' +
    '0e6f4f2b75 fc1171ae772706430 fc12b4f011f5edfaa|f412676dae470e19b',
    'sumprod|fc12b4f011f5edfaa fc12b900e6f4f2b75 fc1171ae772706430/fbb4' +
    '546556310a241 f402d99b808b58124 fc016870e1c6307c0|fc1656df3a9e0347' +
    'e',
    'sumprod|fc12b4f011f5edfaa fc12b900e6f4f2b75 fc1171ae772706430/fc11' +
    '71ae772706430 fc12b900e6f4f2b75 fc12b4f011f5edfaa|f4275baafb09a858' +
    'b',
    'sumprod|fc12b4f011f5edfaa fc12b900e6f4f2b75 fc1171ae772706430/f412' +
    'b4f011f5edfaa f412b900e6f4f2b75 f41171ae772706430|fc2799bb3528526e' +
    'b',
    'hypots|fc10067c3e11be690 f4122dd6f18404028 fc1186da03aa84bfc|f4126' +
    'd85033b864c8',
    'fsum|fc10067c3e11be690 f4122dd6f18404028 fc1186da03aa84bfc|f40f465' +
    '7015290430',
    'prod|fc10067c3e11be690 f4122dd6f18404028 fc1186da03aa84bfc|f435d88' +
    '32ff5a38fa',
    'dist|fc10067c3e11be690 f4122dd6f18404028 fc1186da03aa84bfc/fef4270' +
    '0c65a3e468 f411272d510c5fba0 fbfe4f7bc9b44b240|f6f42700c65a3e468',
    'dist|fc10067c3e11be690 f4122dd6f18404028 fc1186da03aa84bfc/f4122dd' +
    '6f18404028 fc1186da03aa84bfc fc10067c3e11be690|f4133be436e54e1dd',
    'sumprod|fc10067c3e11be690 f4122dd6f18404028 fc1186da03aa84bfc/fef4' +
    '2700c65a3e468 f411272d510c5fba0 fbfe4f7bc9b44b240|f7052e79f6e711f4' +
    'f',
    'sumprod|fc10067c3e11be690 f4122dd6f18404028 fc1186da03aa84bfc/fc11' +
    '86da03aa84bfc f4122dd6f18404028 fc10067c3e11be690|f425c8135c70a9a0' +
    '7',
    'sumprod|fc10067c3e11be690 f4122dd6f18404028 fc1186da03aa84bfc/f410' +
    '067c3e11be690 fc122dd6f18404028 f41186da03aa84bfc|fc2604f2482a0c6d' +
    '1',
    'hypots|f4011802c7f68a0c0 f401a6d8d86256fc0 f403da253ed2063a4 fc040' +
    '10fee292f5d8 fc03eb7c1559de588|f404b0145446ec674',
    'fsum|f4011802c7f68a0c0 f401a6d8d86256fc0 f403da253ed2063a4 fc04010' +
    'fee292f5d8 fc03eb7c1559de588|fc0363bfcac3fe974',
    'prod|f4011802c7f68a0c0 f401a6d8d86256fc0 f403da253ed2063a4 fc04010' +
    'fee292f5d8 fc03eb7c1559de588|f4129cdb0bb5e22f3',
    'dist|f4011802c7f68a0c0 f401a6d8d86256fc0 f403da253ed2063a4 fc04010' +
    'fee292f5d8 fc03eb7c1559de588/f40232d15eb582b8c f40284ba05ac475e0 f' +
    'a0754b75612b3cf0 f41145a986897b104 fd156650e68222ed1|f5156650e6822' +
    '2ed1',
    'dist|f4011802c7f68a0c0 f401a6d8d86256fc0 f403da253ed2063a4 fc04010' +
    'fee292f5d8 fc03eb7c1559de588/f401a6d8d86256fc0 f403da253ed2063a4 f' +
    'c04010fee292f5d8 fc03eb7c1559de588 f4011802c7f68a0c0|f4052ae6dd46c' +
    'a906',
    'sumprod|f4011802c7f68a0c0 f401a6d8d86256fc0 f403da253ed2063a4 fc04' +
    '010fee292f5d8 fc03eb7c1559de588/f40232d15eb582b8c f40284ba05ac475e' +
    '0 fa0754b75612b3cf0 f41145a986897b104 fd156650e68222ed1|f51a57f56b' +
    '96d6223',
    'sumprod|f4011802c7f68a0c0 f401a6d8d86256fc0 f403da253ed2063a4 fc04' +
    '010fee292f5d8 fc03eb7c1559de588/fc03eb7c1559de588 fc04010fee292f5d' +
    '8 f403da253ed2063a4 f401a6d8d86256fc0 f4011802c7f68a0c0|f4067192d3' +
    '3ea32d3',
    'sumprod|f4011802c7f68a0c0 f401a6d8d86256fc0 f403da253ed2063a4 fc04' +
    '010fee292f5d8 fc03eb7c1559de588/fc011802c7f68a0c0 fc01a6d8d86256fc' +
    '0 fc03da253ed2063a4 f404010fee292f5d8 f403eb7c1559de588|fc0a6ca24f' +
    '0652581',
    'hypots|fc0119b4354462cf8 f400c2afed45b81e0 fc014c19701c58f20 fbfc5' +
    '5ea9b364c200 fc043ae76957853c2|f40440d0ea0e0e5fa',
    'fsum|fc0119b4354462cf8 f400c2afed45b81e0 fc014c19701c58f20 fbfc55e' +
    'a9b364c200 fc043ae76957853c2|fc046ccc09ca777e9',
    'prod|fc0119b4354462cf8 f400c2afed45b81e0 fc014c19701c58f20 fbfc55e' +
    'a9b364c200 fc043ae76957853c2|f408083fe97f88706',
    'dist|fc0119b4354462cf8 f400c2afed45b81e0 fc014c19701c58f20 fbfc55e' +
    'a9b364c200 fc043ae76957853c2/f8062fecb344f61fb ff792b6c3a07ceaa9 f' +
    '0d3d0be19cc204e8 fc042cfa11d0a0880 fc0357b23dad3b3f8|f7792b6c3a07c' +
    'eaa9',
    'dist|fc0119b4354462cf8 f400c2afed45b81e0 fc014c19701c58f20 fbfc55e' +
    'a9b364c200 fc043ae76957853c2/f400c2afed45b81e0 fc014c19701c58f20 f' +
    'bfc55ea9b364c200 fc043ae76957853c2 fc0119b4354462cf8|f404b07ad6b02' +
    '389c',
    'sumprod|fc0119b4354462cf8 f400c2afed45b81e0 fc014c19701c58f20 fbfc' +
    '55ea9b364c200 fc043ae76957853c2/f8062fecb344f61fb ff792b6c3a07ceaa' +
    '9 f0d3d0be19cc204e8 fc042cfa11d0a0880 fc0357b23dad3b3f8|ff7b079101' +
    '4110edf',
    'sumprod|fc0119b4354462cf8 f400c2afed45b81e0 fc014c19701c58f20 fbfc' +
    '55ea9b364c200 fc043ae76957853c2/fc043ae76957853c2 fbfc55ea9b364c20' +
    '0 fc014c19701c58f20 f400c2afed45b81e0 fc0119b4354462cf8|f4077445d6' +
    '03a6032',
    'sumprod|fc0119b4354462cf8 f400c2afed45b81e0 fc014c19701c58f20 fbfc' +
    '55ea9b364c200 fc043ae76957853c2/f40119b4354462cf8 fc00c2afed45b81e' +
    '0 f4014c19701c58f20 f3fc55ea9b364c200 f4043ae76957853c2|fc09920af3' +
    'a050c43',
    'hypots|fc03b4c447bfca740 f403131ca28f67482 f4038681eca53ba00 f4038' +
    'cf9f140d3368 f400407bd0bb96ce0|f4047c2db47a19177',
    'fsum|fc03b4c447bfca740 f403131ca28f67482 f4038681eca53ba00 f4038cf' +
    '9f140d3368 f400407bd0bb96ce0|f4044cf1d9668f423',
    'prod|fc03b4c447bfca740 f403131ca28f67482 f4038681eca53ba00 f4038cf' +
    '9f140d3368 f400407bd0bb96ce0|fc125b7cbd7fddc61',
    'dist|fc03b4c447bfca740 f403131ca28f67482 f4038681eca53ba00 f4038cf' +
    '9f140d3368 f400407bd0bb96ce0/f402d2556fdc6d964 f8ebe2321421feebd f' +
    '410ee2f05f1b6c48 fbd5bd8769007b89b fc126df4c487c48cf|f412823ecbd65' +
    '3e65',
    'dist|fc03b4c447bfca740 f403131ca28f67482 f4038681eca53ba00 f4038cf' +
    '9f140d3368 f400407bd0bb96ce0/f403131ca28f67482 f4038681eca53ba00 f' +
    '4038cf9f140d3368 f400407bd0bb96ce0 fc03b4c447bfca740|f404d3acfa2b0' +
    '3a8c',
    'sumprod|fc03b4c447bfca740 f403131ca28f67482 f4038681eca53ba00 f403' +
    '8cf9f140d3368 f400407bd0bb96ce0/f402d2556fdc6d964 f8ebe2321421feeb' +
    'd f410ee2f05f1b6c48 fbd5bd8769007b89b fc126df4c487c48cf|f415065c44' +
    '615dd15',
    'sumprod|fc03b4c447bfca740 f403131ca28f67482 f4038681eca53ba00 f403' +
    '8cf9f140d3368 f400407bd0bb96ce0/f400407bd0bb96ce0 f4038cf9f140d336' +
    '8 f4038681eca53ba00 f403131ca28f67482 fc03b4c447bfca740|f409480df1' +
    '05df1fb',
    'sumprod|fc03b4c447bfca740 f403131ca28f67482 f4038681eca53ba00 f403' +
    '8cf9f140d3368 f400407bd0bb96ce0/f403b4c447bfca740 fc03131ca28f6748' +
    '2 fc038681eca53ba00 fc038cf9f140d3368 fc00407bd0bb96ce0|fc0a1a4bdb' +
    'f9b6533',
    'hypots|f4043ebc0c9b20c0a f4030cd9d4a29be18 f401ae9c9f8fc5430 f4038' +
    '5724efb42598 f4043acd719382642|f404fd7caaf102ae1',
    'fsum|f4043ebc0c9b20c0a f4030cd9d4a29be18 f401ae9c9f8fc5430 f403857' +
    '24efb42598 f4043acd719382642|f405fc4191f7c5755',
    'prod|f4043ebc0c9b20c0a f4030cd9d4a29be18 f401ae9c9f8fc5430 f403857' +
    '24efb42598 f4043acd719382642|f41507534dd4337f2',
    'dist|f4043ebc0c9b20c0a f4030cd9d4a29be18 f401ae9c9f8fc5430 f403857' +
    '24efb42598 f4043acd719382642/f3f672cf4bc92f852 fc12a523da888ce7f f' +
    '4041eba96a4fd484 f3f41a8c3b013aeab f41237f0756e6f38e|f413060a41f4f' +
    '8630',
    'dist|f4043ebc0c9b20c0a f4030cd9d4a29be18 f401ae9c9f8fc5430 f403857' +
    '24efb42598 f4043acd719382642/f4030cd9d4a29be18 f401ae9c9f8fc5430 f' +
    '40385724efb42598 f4043acd719382642 f4043ebc0c9b20c0a|f4041168aef14' +
    'e475',
    'sumprod|f4043ebc0c9b20c0a f4030cd9d4a29be18 f401ae9c9f8fc5430 f403' +
    '85724efb42598 f4043acd719382642/f3f672cf4bc92f852 fc12a523da888ce7' +
    'f f4041eba96a4fd484 f3f41a8c3b013aeab f41237f0756e6f38e|f41644e88c' +
    '8d9e762',
    'sumprod|f4043ebc0c9b20c0a f4030cd9d4a29be18 f401ae9c9f8fc5430 f403' +
    '85724efb42598 f4043acd719382642/f4043acd719382642 f40385724efb4259' +
    '8 f401ae9c9f8fc5430 f4030cd9d4a29be18 f4043ebc0c9b20c0a|f40af3dad9' +
    '883d48a',
    'sumprod|f4043ebc0c9b20c0a f4030cd9d4a29be18 f401ae9c9f8fc5430 f403' +
    '85724efb42598 f4043acd719382642/fc043ebc0c9b20c0a fc030cd9d4a29be1' +
    '8 fc01ae9c9f8fc5430 fc0385724efb42598 fc043acd719382642|fc0afafc7e' +
    '3c3823e',
    'hypots|f92a9d6e6f7f8582f fedd1727288d78ba2 f3a77183ebb87b494 f5a2f' +
    'b04a877da7af f83a4ac23d8a90ada|f6dd1727288d78ba2',
    'fsum|f92a9d6e6f7f8582f fedd1727288d78ba2 f3a77183ebb87b494 f5a2fb0' +
    '4a877da7af f83a4ac23d8a90ada|fedd1727288d78ba2',
    'prod|f92a9d6e6f7f8582f fedd1727288d78ba2 f3a77183ebb87b494 f5a2fb0' +
    '4a877da7af f83a4ac23d8a90ada|f990a0498ce24664d',
    'dist|f92a9d6e6f7f8582f fedd1727288d78ba2 f3a77183ebb87b494 f5a2fb0' +
    '4a877da7af f83a4ac23d8a90ada/f3fa023f3119677eb f411f5ef5a9d62454 f' +
    '4040d26cef17d2ae fbff0ee78f487f480 f412217c18608fc34|f6dd1727288d7' +
    '8ba2',
    'dist|f92a9d6e6f7f8582f fedd1727288d78ba2 f3a77183ebb87b494 f5a2fb0' +
    '4a877da7af f83a4ac23d8a90ada/fedd1727288d78ba2 f3a77183ebb87b494 f' +
    '5a2fb04a877da7af f83a4ac23d8a90ada f92a9d6e6f7f8582f|f6dd8ac82af70' +
    '2a8e',
    'sumprod|f92a9d6e6f7f8582f fedd1727288d78ba2 f3a77183ebb87b494 f5a2' +
    'fb04a877da7af f83a4ac23d8a90ada/f3fa023f3119677eb f411f5ef5a9d6245' +
    '4 f4040d26cef17d2ae fbff0ee78f487f480 f412217c18608fc34|fef011aa51' +
    '5d8de31',
    'sumprod|f92a9d6e6f7f8582f fedd1727288d78ba2 f3a77183ebb87b494 f5a2' +
    'fb04a877da7af f83a4ac23d8a90ada/f83a4ac23d8a90ada f5a2fb04a877da7a' +
    'f f3a77183ebb87b494 fedd1727288d78ba2 f92a9d6e6f7f8582f|ffff000000' +
    '0000000',
    'sumprod|f92a9d6e6f7f8582f fedd1727288d78ba2 f3a77183ebb87b494 f5a2' +
    'fb04a877da7af f83a4ac23d8a90ada/f12a9d6e6f7f8582f f6dd1727288d78ba' +
    '2 fba77183ebb87b494 fda2fb04a877da7af f03a4ac23d8a90ada|ffff000000' +
    '0000000',
    'hypots|fb74a3dce9b62f4ae fb65cf121f50a5a2f fa0178b9f72f6cfd2 fd220' +
    'e51ef8d5848c fdd31013bbcd39596|f5d31013bbcd39596',
    'fsum|fb74a3dce9b62f4ae fb65cf121f50a5a2f fa0178b9f72f6cfd2 fd220e5' +
    '1ef8d5848c fdd31013bbcd39596|fdd31013bbcd39596',
    'prod|fb74a3dce9b62f4ae fb65cf121f50a5a2f fa0178b9f72f6cfd2 fd220e5' +
    '1ef8d5848c fdd31013bbcd39596|fbd5399158f79d304',
    'dist|fb74a3dce9b62f4ae fb65cf121f50a5a2f fa0178b9f72f6cfd2 fd220e5' +
    '1ef8d5848c fdd31013bbcd39596/f3d2cdf614cc97ad5 fc0323e33ed029dce f' +
    'c0341e5cd112c5f2 fc03e3d8064243e2b fc10110c1209b491c|f5d31013bbcd3' +
    '9596',
    'dist|fb74a3dce9b62f4ae fb65cf121f50a5a2f fa0178b9f72f6cfd2 fd220e5' +
    '1ef8d5848c fdd31013bbcd39596/fb65cf121f50a5a2f fa0178b9f72f6cfd2 f' +
    'd220e51ef8d5848c fdd31013bbcd39596 fb74a3dce9b62f4ae|f5d380c66d220' +
    '305b',
    'sumprod|fb74a3dce9b62f4ae fb65cf121f50a5a2f fa0178b9f72f6cfd2 fd22' +
    '0e51ef8d5848c fdd31013bbcd39596/f3d2cdf614cc97ad5 fc0323e33ed029dc' +
    'e fc0341e5cd112c5f2 fc03e3d8064243e2b fc10110c1209b491c|f5e42231df' +
    '5e5b95d',
    'sumprod|fb74a3dce9b62f4ae fb65cf121f50a5a2f fa0178b9f72f6cfd2 fd22' +
    '0e51ef8d5848c fdd31013bbcd39596/fdd31013bbcd39596 fd220e51ef8d5848' +
    'c fa0178b9f72f6cfd2 fb65cf121f50a5a2f fb74a3dce9b62f4ae|f549be3b15' +
    'b9df731',
    'sumprod|fb74a3dce9b62f4ae fb65cf121f50a5a2f fa0178b9f72f6cfd2 fd22' +
    '0e51ef8d5848c fdd31013bbcd39596/f374a3dce9b62f4ae f365cf121f50a5a2' +
    'f f20178b9f72f6cfd2 f5220e51ef8d5848c f5d31013bbcd39596|ffa72129f0' +
    '998419e',
    'hypots|fc6f06e113172bdf5 fb5c6e6d3c5f38e1e f45f7a43f72da108a f0119' +
    '88ecfb243497 f7c8efbfd5272fab3|f7c8efbfd5272fab3',
    'fsum|fc6f06e113172bdf5 fb5c6e6d3c5f38e1e f45f7a43f72da108a f011988' +
    'ecfb243497 f7c8efbfd5272fab3|f7c8efbfd5272fab3',
    'prod|fc6f06e113172bdf5 fb5c6e6d3c5f38e1e f45f7a43f72da108a f011988' +
    'ecfb243497 f7c8efbfd5272fab3|f409ad926baacc289',
    'dist|fc6f06e113172bdf5 fb5c6e6d3c5f38e1e f45f7a43f72da108a f011988' +
    'ecfb243497 f7c8efbfd5272fab3/f403bff4ba4a7470c f419408e3da651d49 f' +
    '3bb4b6468cc1cb12 fc10a0cd7b614e574 fbff1b969508df960|f7c8efbfd5272' +
    'fab3',
    'dist|fc6f06e113172bdf5 fb5c6e6d3c5f38e1e f45f7a43f72da108a f011988' +
    'ecfb243497 f7c8efbfd5272fab3/fb5c6e6d3c5f38e1e f45f7a43f72da108a f' +
    '011988ecfb243497 f7c8efbfd5272fab3 fc6f06e113172bdf5|f7c95e8c37abc' +
    '7bcb',
    'sumprod|fc6f06e113172bdf5 fb5c6e6d3c5f38e1e f45f7a43f72da108a f011' +
    '988ecfb243497 f7c8efbfd5272fab3/f403bff4ba4a7470c f419408e3da651d4' +
    '9 f3bb4b6468cc1cb12 fc10a0cd7b614e574 fbff1b969508df960|ffc9129655' +
    'd28658a',
    'sumprod|fc6f06e113172bdf5 fb5c6e6d3c5f38e1e f45f7a43f72da108a f011' +
    '988ecfb243497 f7c8efbfd5272fab3/f7c8efbfd5272fab3 f011988ecfb24349' +
    '7 f45f7a43f72da108a fb5c6e6d3c5f38e1e fc6f06e113172bdf5|ffff000000' +
    '0000000',
    'sumprod|fc6f06e113172bdf5 fb5c6e6d3c5f38e1e f45f7a43f72da108a f011' +
    '988ecfb243497 f7c8efbfd5272fab3/f46f06e113172bdf5 f35c6e6d3c5f38e1' +
    'e fc5f7a43f72da108a f811988ecfb243497 ffc8efbfd5272fab3|ffff000000' +
    '0000000',
    'hypots|f25077201610f7f8a f129c3f83f57fc771 fb784e1e8ec8c25c5 f3047' +
    '0fba09d43d13 f65f2a86cba057bf2|f65f2a86cba057bf2',
    'fsum|f25077201610f7f8a f129c3f83f57fc771 fb784e1e8ec8c25c5 f30470f' +
    'ba09d43d13 f65f2a86cba057bf2|f65f2a86cba057bf2',
    'prod|f25077201610f7f8a f129c3f83f57fc771 fb784e1e8ec8c25c5 f30470f' +
    'ba09d43d13 f65f2a86cba057bf2|f8000000000000000',
    'dist|f25077201610f7f8a f129c3f83f57fc771 fb784e1e8ec8c25c5 f30470f' +
    'ba09d43d13 f65f2a86cba057bf2/fc12674d281c492c0 fc01c86accefd99c0 f' +
    'baf2a58ba10e0e5d fbfec551d5ab690c0 f40e89df1419d0840|f65f2a86cba05' +
    '7bf2',
    'dist|f25077201610f7f8a f129c3f83f57fc771 fb784e1e8ec8c25c5 f30470f' +
    'ba09d43d13 f65f2a86cba057bf2/f129c3f83f57fc771 fb784e1e8ec8c25c5 f' +
    '30470fba09d43d13 f65f2a86cba057bf2 f25077201610f7f8a|f65fa62e275c3' +
    '81f7',
    'sumprod|f25077201610f7f8a f129c3f83f57fc771 fb784e1e8ec8c25c5 f304' +
    '70fba09d43d13 f65f2a86cba057bf2/fc12674d281c492c0 fc01c86accefd99c' +
    '0 fbaf2a58ba10e0e5d fbfec551d5ab690c0 f40e89df1419d0840|f66ecb4d11' +
    '75299ab',
    'sumprod|f25077201610f7f8a f129c3f83f57fc771 fb784e1e8ec8c25c5 f304' +
    '70fba09d43d13 f65f2a86cba057bf2/f65f2a86cba057bf2 f30470fba09d43d1' +
    '3 fb784e1e8ec8c25c5 f129c3f83f57fc771 f25077201610f7f8a|f4b1b570de' +
    'dcb3aa7',
    'sumprod|f25077201610f7f8a f129c3f83f57fc771 fb784e1e8ec8c25c5 f304' +
    '70fba09d43d13 f65f2a86cba057bf2/fa5077201610f7f8a f929c3f83f57fc77' +
    '1 f3784e1e8ec8c25c5 fb0470fba09d43d13 fe5f2a86cba057bf2|ffff000000' +
    '0000000',
    'hypots|f3c22e027226fb142 fbdcce317a8064896 fbc244b79fab0424a fbf0e' +
    '7d90e157b67a f3a4bb6a37f7766f3|f3f0e7d90e157c429',
    'fsum|f3c22e027226fb142 fbdcce317a8064896 fbc244b79fab0424a fbf0e7d' +
    '90e157b67a f3a4bb6a37f7766f3|fbf0e7d92af893100',
    'prod|f3c22e027226fb142 fbdcce317a8064896 fbc244b79fab0424a fbf0e7d' +
    '90e157b67a f3a4bb6a37f7766f3|fafb1d5c686d85959',
    'dist|f3c22e027226fb142 fbdcce317a8064896 fbc244b79fab0424a fbf0e7d' +
    '90e157b67a f3a4bb6a37f7766f3/f403369980f8ea642 fc11f0d3e85c706ae f' +
    '410eed3018449e50 f284724b230534eb0 f39a56c22e8c6860a|f4121582f3481' +
    'b7ee',
    'dist|f3c22e027226fb142 fbdcce317a8064896 fbc244b79fab0424a fbf0e7d' +
    '90e157b67a f3a4bb6a37f7766f3/fbdcce317a8064896 fbc244b79fab0424a f' +
    'bf0e7d90e157b67a f3a4bb6a37f7766f3 f3c22e027226fb142|f3f158f5e5cf7' +
    'df55',
    'sumprod|f3c22e027226fb142 fbdcce317a8064896 fbc244b79fab0424a fbf0' +
    'e7d90e157b67a f3a4bb6a37f7766f3/f403369980f8ea642 fc11f0d3e85c706a' +
    'e f410eed3018449e50 f284724b230534eb0 f39a56c22e8c6860a|f3efc07f39' +
    'ab01878',
    'sumprod|f3c22e027226fb142 fbdcce317a8064896 fbc244b79fab0424a fbf0' +
    'e7d90e157b67a f3a4bb6a37f7766f3/f3a4bb6a37f7766f3 fbf0e7d90e157b67' +
    'a fbc244b79fab0424a fbdcce317a8064896 f3c22e027226fb142|f3cfb86400' +
    'b449d2c',
    'sumprod|f3c22e027226fb142 fbdcce317a8064896 fbc244b79fab0424a fbf0' +
    'e7d90e157b67a f3a4bb6a37f7766f3/fbc22e027226fb142 f3dcce317a806489' +
    '6 f3c244b79fab0424a f3f0e7d90e157b67a fba4bb6a37f7766f3|fbe2d0d5c5' +
    'cf4ffc2',
    'hypots|fb9dab884ccaa3f2d f3e3986b362042d8d fbf66739822b262dc f3e0f' +
    '50c6e81ce249 f3fb4eafac5d4a09d|f3fb4edfdae2ab3b9',
    'fsum|fb9dab884ccaa3f2d f3e3986b362042d8d fbf66739822b262dc f3e0f50' +
    'c6e81ce249 f3fb4eafac5d4a09d|f3fb4375e222fd9c5',
    'prod|fb9dab884ccaa3f2d f3e3986b362042d8d fbf66739822b262dc f3e0f50' +
    'c6e81ce249 f3fb4eafac5d4a09d|f3583221c98f15524',
    'dist|fb9dab884ccaa3f2d f3e3986b362042d8d fbf66739822b262dc f3e0f50' +
    'c6e81ce249 f3fb4eafac5d4a09d/f39abb2baaf5a9c1c f40201d22511c70f0 f' +
    '7bf790447f864ae1 fdd20265666be77b8 fbffa89c22be40d00|f7bf790447f86' +
    '4ae1',
    'dist|fb9dab884ccaa3f2d f3e3986b362042d8d fbf66739822b262dc f3e0f50' +
    'c6e81ce249 f3fb4eafac5d4a09d/f3e3986b362042d8d fbf66739822b262dc f' +
    '3e0f50c6e81ce249 f3fb4eafac5d4a09d fb9dab884ccaa3f2d|f3fbd9957ea73' +
    '903c',
    'sumprod|fb9dab884ccaa3f2d f3e3986b362042d8d fbf66739822b262dc f3e0' +
    'f50c6e81ce249 f3fb4eafac5d4a09d/f39abb2baaf5a9c1c f40201d22511c70f' +
    '0 f7bf790447f864ae1 fdd20265666be77b8 fbffa89c22be40d00|ffb70884d9' +
    '4a89fe6',
    'sumprod|fb9dab884ccaa3f2d f3e3986b362042d8d fbf66739822b262dc f3e0' +
    'f50c6e81ce249 f3fb4eafac5d4a09d/f3fb4eafac5d4a09d f3e0f50c6e81ce24' +
    '9 fbf66739822b262dc f3e3986b362042d8d fb9dab884ccaa3f2d|f3edf81258' +
    '00419a9',
    'sumprod|fb9dab884ccaa3f2d f3e3986b362042d8d fbf66739822b262dc f3e0' +
    'f50c6e81ce249 f3fb4eafac5d4a09d/f39dab884ccaa3f2d fbe3986b362042d8' +
    'd f3f66739822b262dc fbe0f50c6e81ce249 fbfb4eafac5d4a09d|fbf7b60ce2' +
    'e688dc9',
    'hypots|fbf405960343b6908 fbabcf232280299ce f3e66bd564b423f89 fbae2' +
    'f45f67a26496 f3d2074b32a84f2ad|f3f40596035386f14',
    'fsum|fbf405960343b6908 fbabcf232280299ce f3e66bd564b423f89 fbae2f4' +
    '5f67a26496 f3d2074b32a84f2ad|fbf4059053ede1ed2',
    'prod|fbf405960343b6908 fbabcf232280299ce f3e66bd564b423f89 fbae2f4' +
    '5f67a26496 f3d2074b32a84f2ad|fb0a99be44cef9cc3',
    'dist|fbf405960343b6908 fbabcf232280299ce f3e66bd564b423f89 fbae2f4' +
    '5f67a26496 f3d2074b32a84f2ad/f400e9abc8d001370 fc01a178f7077de70 f' +
    'c035437dea90a603 fc036b8885107e860 f402f08cc0b24eae0|f4041cafbc51e' +
    'b322',
    'dist|fbf405960343b6908 fbabcf232280299ce f3e66bd564b423f89 fbae2f4' +
    '5f67a26496 f3d2074b32a84f2ad/fbabcf232280299ce f3e66bd564b423f89 f' +
    'bae2f45f67a26496 f3d2074b32a84f2ad fbf405960343b6908|f3f471f03e696' +
    '8b2e',
    'sumprod|fbf405960343b6908 fbabcf232280299ce f3e66bd564b423f89 fbae' +
    '2f45f67a26496 f3d2074b32a84f2ad/f400e9abc8d001370 fc01a178f7077de7' +
    '0 fc035437dea90a603 fc036b8885107e860 f402f08cc0b24eae0|fbf5f49785' +
    '7a6655a',
    'sumprod|fbf405960343b6908 fbabcf232280299ce f3e66bd564b423f89 fbae' +
    '2f45f67a26496 f3d2074b32a84f2ad/f3d2074b32a84f2ad fbae2f45f67a2649' +
    '6 f3e66bd564b423f89 fbabcf232280299ce fbf405960343b6908|f3cdfcae8d' +
    'd712f90',
    'sumprod|fbf405960343b6908 fbabcf232280299ce f3e66bd564b423f89 fbae' +
    '2f45f67a26496 f3d2074b32a84f2ad/f3f405960343b6908 f3abcf232280299c' +
    'e fbe66bd564b423f89 f3ae2f45f67a26496 fbd2074b32a84f2ad|fbe90b4b3a' +
    'b037151',
    'hypots|f3bb97b2b5973bfe0 fbcfe002b4ef4f7fa f3fb2f68746c53035 f3bf1' +
    '677be1c92647 f3be92806d18c7665|f3fb2f68746c53035',
    'fsum|f3bb97b2b5973bfe0 fbcfe002b4ef4f7fa f3fb2f68746c53035 f3bf167' +
    '7be1c92647 f3be92806d18c7665|f3fb2f68746c52e55',
    'prod|f3bb97b2b5973bfe0 fbcfe002b4ef4f7fa f3fb2f68746c53035 f3bf167' +
    '7be1c92647 f3be92806d18c7665|fb088361c0b07a4fc',
    'dist|f3bb97b2b5973bfe0 fbcfe002b4ef4f7fa f3fb2f68746c53035 f3bf167' +
    '7be1c92647 f3be92806d18c7665/f403c5a34b5e43c08 fb9e484ad8c5bcd1a f' +
    '3bf5c53604a17a2b fc02bf43f6d0b14f0 fc6226f502ec72410|f46226f502ec7' +
    '2410',
    'dist|f3bb97b2b5973bfe0 fbcfe002b4ef4f7fa f3fb2f68746c53035 f3bf167' +
    '7be1c92647 f3be92806d18c7665/fbcfe002b4ef4f7fa f3fb2f68746c53035 f' +
    '3bf1677be1c92647 f3be92806d18c7665 f3bb97b2b5973bfe0|f3fbad1570605' +
    '1c6e',
    'sumprod|f3bb97b2b5973bfe0 fbcfe002b4ef4f7fa f3fb2f68746c53035 f3bf' +
    '1677be1c92647 f3be92806d18c7665/f403c5a34b5e43c08 fb9e484ad8c5bcd1' +
    'a f3bf5c53604a17a2b fc02bf43f6d0b14f0 fc6226f502ec72410|fc21cfc0b6' +
    'cba0988',
    'sumprod|f3bb97b2b5973bfe0 fbcfe002b4ef4f7fa f3fb2f68746c53035 f3bf' +
    '1677be1c92647 f3be92806d18c7665/f3be92806d18c7665 f3bf1677be1c9264' +
    '7 f3fb2f68746c53035 fbcfe002b4ef4f7fa f3bb97b2b5973bfe0|f3f767986e' +
    '373977a',
    'sumprod|f3bb97b2b5973bfe0 fbcfe002b4ef4f7fa f3fb2f68746c53035 f3bf' +
    '1677be1c92647 f3be92806d18c7665/fbbb97b2b5973bfe0 f3cfe002b4ef4f7f' +
    'a fbfb2f68746c53035 fbbf1677be1c92647 fbbe92806d18c7665|fbf767986e' +
    '373977a',
    'hypots|fc100cc900df03128 fc12dca759dd17294 f411f0db8ac1581b0 fc125' +
    '796da6d48a99 f41218dd4a65695d4|f4135e21c3edbfa56',
    'fsum|fc100cc900df03128 fc12dca759dd17294 f411f0db8ac1581b0 fc12579' +
    '6da6d48a99 f41218dd4a65695d4|fc12662564bc0b2cb',
    'prod|fc100cc900df03128 fc12dca759dd17294 f411f0db8ac1581b0 fc12579' +
    '6da6d48a99 f41218dd4a65695d4|fc5d6590fdea09091',
    'dist|fc100cc900df03128 fc12dca759dd17294 f411f0db8ac1581b0 fc12579' +
    '6da6d48a99 f41218dd4a65695d4/f401efbe9b8187760 fbff1dbcfc0674bc0 f' +
    '4037d4efb5e96400 f3d03b3271c865bf8 fc035bb2154bf4a37|f4135e21c7da1' +
    '70d1',
    'dist|fc100cc900df03128 fc12dca759dd17294 f411f0db8ac1581b0 fc12579' +
    '6da6d48a99 f41218dd4a65695d4/fc12dca759dd17294 f411f0db8ac1581b0 f' +
    'c125796da6d48a99 f41218dd4a65695d4 fc100cc900df03128|f41437bf1a918' +
    '7f1f',
    'sumprod|fc100cc900df03128 fc12dca759dd17294 f411f0db8ac1581b0 fc12' +
    '5796da6d48a99 f41218dd4a65695d4/f401efbe9b8187760 fbff1dbcfc0674bc' +
    '0 f4037d4efb5e96400 f3d03b3271c865bf8 fc035bb2154bf4a37|fc1156df51' +
    'eb299c1',
    'sumprod|fc100cc900df03128 fc12dca759dd17294 f411f0db8ac1581b0 fc12' +
    '5796da6d48a99 f41218dd4a65695d4/f41218dd4a65695d4 fc125796da6d48a9' +
    '9 f411f0db8ac1581b0 fc12dca759dd17294 fc100cc900df03128|f42757473e' +
    '6065c7c',
    'sumprod|fc100cc900df03128 fc12dca759dd17294 f411f0db8ac1581b0 fc12' +
    '5796da6d48a99 f41218dd4a65695d4/f4100cc900df03128 f412dca759dd1729' +
    '4 fc11f0db8ac1581b0 f4125796da6d48a99 fc1218dd4a65695d4|fc27dee058' +
    '3231479',
    'hypots|f411a9cf1815f1ef0 f4124daf36b826bc4 fc108ef7e990f785c f4127' +
    '0c8f073e3cee f412d4dc1e480e21e|f4136967a69925f38',
    'fsum|f411a9cf1815f1ef0 f4124daf36b826bc4 fc108ef7e990f785c f41270c' +
    '8f073e3cee f412d4dc1e480e21e|f414411f75c6b4f0c',
    'prod|f411a9cf1815f1ef0 f4124daf36b826bc4 fc108ef7e990f785c f41270c' +
    '8f073e3cee f412d4dc1e480e21e|fc5e1d450857548c8',
    'dist|f411a9cf1815f1ef0 f4124daf36b826bc4 fc108ef7e990f785c f41270c' +
    '8f073e3cee f412d4dc1e480e21e/fc123fa586b5a0bfd fc03c67d0e21c73d4 f' +
    'c0e9e13516fd1e90 f4004718d87916830 fc0412ee401e7963a|f413b2d1769d7' +
    'ecd5',
    'dist|f411a9cf1815f1ef0 f4124daf36b826bc4 fc108ef7e990f785c f41270c' +
    '8f073e3cee f412d4dc1e480e21e/f4124daf36b826bc4 fc108ef7e990f785c f' +
    '41270c8f073e3cee f412d4dc1e480e21e f411a9cf1815f1ef0|f41360aa63b55' +
    'e134',
    'sumprod|f411a9cf1815f1ef0 f4124daf36b826bc4 fc108ef7e990f785c f412' +
    '70c8f073e3cee f412d4dc1e480e21e/fc123fa586b5a0bfd fc03c67d0e21c73d' +
    '4 fc0e9e13516fd1e90 f4004718d87916830 fc0412ee401e7963a|fc24ff99db' +
    '9a5d306',
    'sumprod|f411a9cf1815f1ef0 f4124daf36b826bc4 fc108ef7e990f785c f412' +
    '70c8f073e3cee f412d4dc1e480e21e/f412d4dc1e480e21e f41270c8f073e3ce' +
    'e fc108ef7e990f785c f4124daf36b826bc4 f411a9cf1815f1ef0|f427bd0731' +
    'bc6ddf7',
    'sumprod|f411a9cf1815f1ef0 f4124daf36b826bc4 fc108ef7e990f785c f412' +
    '70c8f073e3cee f412d4dc1e480e21e/fc11a9cf1815f1ef0 fc124daf36b826bc' +
    '4 f4108ef7e990f785c fc1270c8f073e3cee fc12d4dc1e480e21e|fc27fe357d' +
    'd368b05',
    'hypots|fc12a2a8e345645f3 f4121932fea5e2b7e f411958038f068b80 fc124' +
    '087a962775b0 fc11bde698db95f62|f4134ea0b5fbf156a',
    'fsum|fc12a2a8e345645f3 f4121932fea5e2b7e f411958038f068b80 fc12408' +
    '7a962775b0 fc11bde698db95f62|fc12de30bdf78fa16',
    'prod|fc12a2a8e345645f3 f4121932fea5e2b7e f411958038f068b80 fc12408' +
    '7a962775b0 fc11bde698db95f62|fc5e8d26446608300',
    'dist|fc12a2a8e345645f3 f4121932fea5e2b7e f411958038f068b80 fc12408' +
    '7a962775b0 fc11bde698db95f62/f520675d39a4abcc2 fae43bcd46b972954 f' +
    '07a27bc3d3226d6e fbb9e200964900d17 f403af553c04e7668|f520675d39a4a' +
    'bcc2',
    'dist|fc12a2a8e345645f3 f4121932fea5e2b7e f411958038f068b80 fc12408' +
    '7a962775b0 fc11bde698db95f62/f4121932fea5e2b7e f411958038f068b80 f' +
    'c124087a962775b0 fc11bde698db95f62 fc12a2a8e345645f3|f413c41b64607' +
    'c140',
    'sumprod|fc12a2a8e345645f3 f4121932fea5e2b7e f411958038f068b80 fc12' +
    '4087a962775b0 fc11bde698db95f62/f520675d39a4abcc2 fae43bcd46b97295' +
    '4 f07a27bc3d3226d6e fbb9e200964900d17 f403af553c04e7668|fd3425d9a6' +
    '2ae3dbd',
    'sumprod|fc12a2a8e345645f3 f4121932fea5e2b7e f411958038f068b80 fc12' +
    '4087a962775b0 fc11bde698db95f62/fc11bde698db95f62 fc124087a962775b' +
    '0 f411958038f068b80 f4121932fea5e2b7e fc12a2a8e345645f3|f4247345d2' +
    'b55abc6',
    'sumprod|fc12a2a8e345645f3 f4121932fea5e2b7e f411958038f068b80 fc12' +
    '4087a962775b0 fc11bde698db95f62/f412a2a8e345645f3 fc121932fea5e2b7' +
    'e fc11958038f068b80 f4124087a962775b0 f411bde698db95f62|fc27b567bf' +
    'c16609e',
    'hypots|fc11fec80faf5fc62 fc1259594547df4b4 fc124eefb7044aa92 fc129' +
    'fc7aefdb60a9 fc12c19d2696775aa|f41399c9360f2883b',
    'fsum|fc11fec80faf5fc62 fc1259594547df4b4 fc124eefb7044aa92 fc129fc' +
    '7aefdb60a9 fc12c19d2696775aa|fc14c244766e01cf2',
    'prod|fc11fec80faf5fc62 fc1259594547df4b4 fc124eefb7044aa92 fc129fc' +
    '7aefdb60a9 fc12c19d2696775aa|fc60417251d8128e2',
    'dist|fc11fec80faf5fc62 fc1259594547df4b4 fc124eefb7044aa92 fc129fc' +
    '7aefdb60a9 fc12c19d2696775aa/f3e610a3c42cb391a f403d025750b906dc f' +
    '411bda9b53ed35c8 fb9e4cc7d3a8eb730 fbe25d8614c1329f9|f413d289b6025' +
    '562d',
    'dist|fc11fec80faf5fc62 fc1259594547df4b4 fc124eefb7044aa92 fc129fc' +
    '7aefdb60a9 fc12c19d2696775aa/fc1259594547df4b4 fc124eefb7044aa92 f' +
    'c129fc7aefdb60a9 fc12c19d2696775aa fc11fec80faf5fc62|f411cf0ce1054' +
    'e137',
    'sumprod|fc11fec80faf5fc62 fc1259594547df4b4 fc124eefb7044aa92 fc12' +
    '9fc7aefdb60a9 fc12c19d2696775aa/f3e610a3c42cb391a f403d025750b906d' +
    'c f411bda9b53ed35c8 fb9e4cc7d3a8eb730 fbe25d8614c1329f9|fc25238f41' +
    '8aa6191',
    'sumprod|fc11fec80faf5fc62 fc1259594547df4b4 fc124eefb7044aa92 fc12' +
    '9fc7aefdb60a9 fc12c19d2696775aa/fc12c19d2696775aa fc129fc7aefdb60a' +
    '9 fc124eefb7044aa92 fc1259594547df4b4 fc11fec80faf5fc62|f4283322e0' +
    '58654c1',
    'sumprod|fc11fec80faf5fc62 fc1259594547df4b4 fc124eefb7044aa92 fc12' +
    '9fc7aefdb60a9 fc12c19d2696775aa/f411fec80faf5fc62 f41259594547df4b' +
    '4 f4124eefb7044aa92 f4129fc7aefdb60a9 f412c19d2696775aa|fc2847fa46' +
    '712f567',
    'hypots|f404118fa80c3e572 fc0334364d2ec8956 f4040fb99abb76194 fc038' +
    '309c5cbce1c2 fc027a12703e9277a f400dab83830eb810 fc021675fcfc16724' +
    ' fc043ade341c6e127 fc02d962ae885c6c4 fc03a23bc9a7e3d4b fc0346adf42' +
    '1d4348 fc032a9ef50bbc794 fc0401f4e676413e9 f4032ed12e46ae81c fc030' +
    '5a3c3177b717 fc043957df4ee20fa fc03139dc16e6acb1|f40594649cd670470',
    'fsum|f404118fa80c3e572 fc0334364d2ec8956 f4040fb99abb76194 fc03830' +
    '9c5cbce1c2 fc027a12703e9277a f400dab83830eb810 fc021675fcfc16724 f' +
    'c043ade341c6e127 fc02d962ae885c6c4 fc03a23bc9a7e3d4b fc0346adf421d' +
    '4348 fc032a9ef50bbc794 fc0401f4e676413e9 f4032ed12e46ae81c fc0305a' +
    '3c3177b717 fc043957df4ee20fa fc03139dc16e6acb1|fc068b136223cc414',
    'prod|f404118fa80c3e572 fc0334364d2ec8956 f4040fb99abb76194 fc03830' +
    '9c5cbce1c2 fc027a12703e9277a f400dab83830eb810 fc021675fcfc16724 f' +
    'c043ade341c6e127 fc02d962ae885c6c4 fc03a23bc9a7e3d4b fc0346adf421d' +
    '4348 fc032a9ef50bbc794 fc0401f4e676413e9 f4032ed12e46ae81c fc0305a' +
    '3c3177b717 fc043957df4ee20fa fc03139dc16e6acb1|fc47b4da20c82b45f',
    'dist|f404118fa80c3e572 fc0334364d2ec8956 f4040fb99abb76194 fc03830' +
    '9c5cbce1c2 fc027a12703e9277a f400dab83830eb810 fc021675fcfc16724 f' +
    'c043ade341c6e127 fc02d962ae885c6c4 fc03a23bc9a7e3d4b fc0346adf421d' +
    '4348 fc032a9ef50bbc794 fc0401f4e676413e9 f4032ed12e46ae81c fc0305a' +
    '3c3177b717 fc043957df4ee20fa fc03139dc16e6acb1/f4028c09e7b168400 f' +
    '36916950defd5d4c fc0342e8f0b3e8690 fc117ee520718ef7c fc02937dacde7' +
    '2834 f4106c90292971798 f3d94d206fe13d8a8 f402226af62a7561c f3e7a5a' +
    '32036cd9c5 fbb148287fd8aedc9 f402df9dbad8a80dc fbbe5d23f4593bc3f f' +
    '8fbbc11606255a8a fc03f99b2e6a3aff0 f400c2c069d864ad0 f3bf5d5247dcd' +
    'e645 f3aed9f2c4cb6c5f9|f411a80c01a714739',
    'dist|f404118fa80c3e572 fc0334364d2ec8956 f4040fb99abb76194 fc03830' +
    '9c5cbce1c2 fc027a12703e9277a f400dab83830eb810 fc021675fcfc16724 f' +
    'c043ade341c6e127 fc02d962ae885c6c4 fc03a23bc9a7e3d4b fc0346adf421d' +
    '4348 fc032a9ef50bbc794 fc0401f4e676413e9 f4032ed12e46ae81c fc0305a' +
    '3c3177b717 fc043957df4ee20fa fc03139dc16e6acb1/fc0334364d2ec8956 f' +
    '4040fb99abb76194 fc038309c5cbce1c2 fc027a12703e9277a f400dab83830e' +
    'b810 fc021675fcfc16724 fc043ade341c6e127 fc02d962ae885c6c4 fc03a23' +
    'bc9a7e3d4b fc0346adf421d4348 fc032a9ef50bbc794 fc0401f4e676413e9 f' +
    '4032ed12e46ae81c fc0305a3c3177b717 fc043957df4ee20fa fc03139dc16e6' +
    'acb1 f404118fa80c3e572|f40613d8898bf36c1',
    'sumprod|f404118fa80c3e572 fc0334364d2ec8956 f4040fb99abb76194 fc03' +
    '8309c5cbce1c2 fc027a12703e9277a f400dab83830eb810 fc021675fcfc1672' +
    '4 fc043ade341c6e127 fc02d962ae885c6c4 fc03a23bc9a7e3d4b fc0346adf4' +
    '21d4348 fc032a9ef50bbc794 fc0401f4e676413e9 f4032ed12e46ae81c fc03' +
    '05a3c3177b717 fc043957df4ee20fa fc03139dc16e6acb1/f4028c09e7b16840' +
    '0 f36916950defd5d4c fc0342e8f0b3e8690 fc117ee520718ef7c fc02937dac' +
    'de72834 f4106c90292971798 f3d94d206fe13d8a8 f402226af62a7561c f3e7' +
    'a5a32036cd9c5 fbb148287fd8aedc9 f402df9dbad8a80dc fbbe5d23f4593bc3' +
    'f f8fbbc11606255a8a fc03f99b2e6a3aff0 f400c2c069d864ad0 f3bf5d5247' +
    'dcde645 f3aed9f2c4cb6c5f9|f416368698b909b58',
    'sumprod|f404118fa80c3e572 fc0334364d2ec8956 f4040fb99abb76194 fc03' +
    '8309c5cbce1c2 fc027a12703e9277a f400dab83830eb810 fc021675fcfc1672' +
    '4 fc043ade341c6e127 fc02d962ae885c6c4 fc03a23bc9a7e3d4b fc0346adf4' +
    '21d4348 fc032a9ef50bbc794 fc0401f4e676413e9 f4032ed12e46ae81c fc03' +
    '05a3c3177b717 fc043957df4ee20fa fc03139dc16e6acb1/fc03139dc16e6acb' +
    '1 fc043957df4ee20fa fc0305a3c3177b717 f4032ed12e46ae81c fc0401f4e6' +
    '76413e9 fc032a9ef50bbc794 fc0346adf421d4348 fc03a23bc9a7e3d4b fc02' +
    'd962ae885c6c4 fc043ade341c6e127 fc021675fcfc16724 f400dab83830eb81' +
    '0 fc027a12703e9277a fc038309c5cbce1c2 f4040fb99abb76194 fc0334364d' +
    '2ec8956 f404118fa80c3e572|f40985ee734a95c06',
    'sumprod|f404118fa80c3e572 fc0334364d2ec8956 f4040fb99abb76194 fc03' +
    '8309c5cbce1c2 fc027a12703e9277a f400dab83830eb810 fc021675fcfc1672' +
    '4 fc043ade341c6e127 fc02d962ae885c6c4 fc03a23bc9a7e3d4b fc0346adf4' +
    '21d4348 fc032a9ef50bbc794 fc0401f4e676413e9 f4032ed12e46ae81c fc03' +
    '05a3c3177b717 fc043957df4ee20fa fc03139dc16e6acb1/fc04118fa80c3e57' +
    '2 f40334364d2ec8956 fc040fb99abb76194 f4038309c5cbce1c2 f4027a1270' +
    '3e9277a fc00dab83830eb810 f4021675fcfc16724 f4043ade341c6e127 f402' +
    'd962ae885c6c4 f403a23bc9a7e3d4b f40346adf421d4348 f4032a9ef50bbc79' +
    '4 f40401f4e676413e9 fc032ed12e46ae81c f40305a3c3177b717 f4043957df' +
    '4ee20fa f403139dc16e6acb1|fc0c3f66db47dcfef',
    'hypots|fc041667fe1183070 fc00a650f6a238720 f402a4c74b3192128 f3ff8' +
    '3ec773a03c80 fc02e13eb106d4354 f4015add89e0fe3a0 f403341888d336cd4' +
    ' fc0425197f60d016c fc035e00a8ddb91aa fc03fba0b0b3b101c f40401ca240' +
    '2ec03e fbffe9a871b203b80 fc033a25541fac70f f40431c9e572890e8 fc033' +
    '0f24fc62ce18 f40247ae4ed432a88 fc00050364eefc110|f4056a799ead289f4',
    'fsum|fc041667fe1183070 fc00a650f6a238720 f402a4c74b3192128 f3ff83e' +
    'c773a03c80 fc02e13eb106d4354 f4015add89e0fe3a0 f403341888d336cd4 f' +
    'c0425197f60d016c fc035e00a8ddb91aa fc03fba0b0b3b101c f40401ca2402e' +
    'c03e fbffe9a871b203b80 fc033a25541fac70f f40431c9e572890e8 fc0330f' +
    '24fc62ce18 f40247ae4ed432a88 fc00050364eefc110|fc0507fbb42feddd9',
    'prod|fc041667fe1183070 fc00a650f6a238720 f402a4c74b3192128 f3ff83e' +
    'c773a03c80 fc02e13eb106d4354 f4015add89e0fe3a0 f403341888d336cd4 f' +
    'c0425197f60d016c fc035e00a8ddb91aa fc03fba0b0b3b101c f40401ca2402e' +
    'c03e fbffe9a871b203b80 fc033a25541fac70f f40431c9e572890e8 fc0330f' +
    '24fc62ce18 f40247ae4ed432a88 fc00050364eefc110|f43b753745db19cd7',
    'dist|fc041667fe1183070 fc00a650f6a238720 f402a4c74b3192128 f3ff83e' +
    'c773a03c80 fc02e13eb106d4354 f4015add89e0fe3a0 f403341888d336cd4 f' +
    'c0425197f60d016c fc035e00a8ddb91aa fc03fba0b0b3b101c f40401ca2402e' +
    'c03e fbffe9a871b203b80 fc033a25541fac70f f40431c9e572890e8 fc0330f' +
    '24fc62ce18 f40247ae4ed432a88 fc00050364eefc110/f55d33e7326983113 f' +
    'fb072c8a30914e8e f8a327ef50cd91bb1 f3f8257674a264b11 f6b07959e573d' +
    'c57c f4039784b447e9b60 fc020f35fa74a2004 f30af47e16491272b fc03b0a' +
    '12e8e4db44 f4100bd8e1af9bbc8 f411ffa6590120878 f403a56cc0b70c810 f' +
    '411a8261940db2f0 f4041a6ad0d641eb6 f4128c6ad930a0a16 f8da0f99577bd' +
    '98d3 fc024631326daff0c|f7b072c8a30914e8e',
    'dist|fc041667fe1183070 fc00a650f6a238720 f402a4c74b3192128 f3ff83e' +
    'c773a03c80 fc02e13eb106d4354 f4015add89e0fe3a0 f403341888d336cd4 f' +
    'c0425197f60d016c fc035e00a8ddb91aa fc03fba0b0b3b101c f40401ca2402e' +
    'c03e fbffe9a871b203b80 fc033a25541fac70f f40431c9e572890e8 fc0330f' +
    '24fc62ce18 f40247ae4ed432a88 fc00050364eefc110/fc00a650f6a238720 f' +
    '402a4c74b3192128 f3ff83ec773a03c80 fc02e13eb106d4354 f4015add89e0f' +
    'e3a0 f403341888d336cd4 fc0425197f60d016c fc035e00a8ddb91aa fc03fba' +
    '0b0b3b101c f40401ca2402ec03e fbffe9a871b203b80 fc033a25541fac70f f' +
    '40431c9e572890e8 fc0330f24fc62ce18 f40247ae4ed432a88 fc00050364eef' +
    'c110 fc041667fe1183070|f4061adad6fb68ea9',
    'sumprod|fc041667fe1183070 fc00a650f6a238720 f402a4c74b3192128 f3ff' +
    '83ec773a03c80 fc02e13eb106d4354 f4015add89e0fe3a0 f403341888d336cd' +
    '4 fc0425197f60d016c fc035e00a8ddb91aa fc03fba0b0b3b101c f40401ca24' +
    '02ec03e fbffe9a871b203b80 fc033a25541fac70f f40431c9e572890e8 fc03' +
    '30f24fc62ce18 f40247ae4ed432a88 fc00050364eefc110/f55d33e732698311' +
    '3 ffb072c8a30914e8e f8a327ef50cd91bb1 f3f8257674a264b11 f6b07959e5' +
    '73dc57c f4039784b447e9b60 fc020f35fa74a2004 f30af47e16491272b fc03' +
    'b0a12e8e4db44 f4100bd8e1af9bbc8 f411ffa6590120878 f403a56cc0b70c81' +
    '0 f411a8261940db2f0 f4041a6ad0d641eb6 f4128c6ad930a0a16 f8da0f9957' +
    '7bd98d3 fc024631326daff0c|f7b231d60055d658b',
    'sumprod|fc041667fe1183070 fc00a650f6a238720 f402a4c74b3192128 f3ff' +
    '83ec773a03c80 fc02e13eb106d4354 f4015add89e0fe3a0 f403341888d336cd' +
    '4 fc0425197f60d016c fc035e00a8ddb91aa fc03fba0b0b3b101c f40401ca24' +
    '02ec03e fbffe9a871b203b80 fc033a25541fac70f f40431c9e572890e8 fc03' +
    '30f24fc62ce18 f40247ae4ed432a88 fc00050364eefc110/fc00050364eefc11' +
    '0 f40247ae4ed432a88 fc0330f24fc62ce18 f40431c9e572890e8 fc033a2554' +
    '1fac70f fbffe9a871b203b80 f40401ca2402ec03e fc03fba0b0b3b101c fc03' +
    '5e00a8ddb91aa fc0425197f60d016c f403341888d336cd4 f4015add89e0fe3a' +
    '0 fc02e13eb106d4354 f3ff83ec773a03c80 f402a4c74b3192128 fc00a650f6' +
    'a238720 fc041667fe1183070|f40b0cf153069a6f1',
    'sumprod|fc041667fe1183070 fc00a650f6a238720 f402a4c74b3192128 f3ff' +
    '83ec773a03c80 fc02e13eb106d4354 f4015add89e0fe3a0 f403341888d336cd' +
    '4 fc0425197f60d016c fc035e00a8ddb91aa fc03fba0b0b3b101c f40401ca24' +
    '02ec03e fbffe9a871b203b80 fc033a25541fac70f f40431c9e572890e8 fc03' +
    '30f24fc62ce18 f40247ae4ed432a88 fc00050364eefc110/f4041667fe118307' +
    '0 f400a650f6a238720 fc02a4c74b3192128 fbff83ec773a03c80 f402e13eb1' +
    '06d4354 fc015add89e0fe3a0 fc03341888d336cd4 f40425197f60d016c f403' +
    '5e00a8ddb91aa f403fba0b0b3b101c fc0401ca2402ec03e f3ffe9a871b203b8' +
    '0 f4033a25541fac70f fc0431c9e572890e8 f40330f24fc62ce18 fc0247ae4e' +
    'd432a88 f400050364eefc110|fc0c009e17448c768',
    'hypots|fc02453b48d0a484a f4007a76ed84dc970 f40264c84cd70d158 f4034' +
    'f9da56f08542 f403c930db06a934c f404276e169510510 fc03adcbe5939ae4c' +
    ' f4039f3c1c96c5a38 fc03b892de955b6ee fc01c9ace6aab5078 fc015f87317' +
    '7a6598 f402c82b7c1340268 f403334255674ce1c f4036e30c723b1044 fc041' +
    'de6fc0e1aaf3 fc03369b9a5ad2600 fc031107e56b19128|f40568b750eeeeb8b',
    'fsum|fc02453b48d0a484a f4007a76ed84dc970 f40264c84cd70d158 f4034f9' +
    'da56f08542 f403c930db06a934c f404276e169510510 fc03adcbe5939ae4c f' +
    '4039f3c1c96c5a38 fc03b892de955b6ee fc01c9ace6aab5078 fc015f873177a' +
    '6598 f402c82b7c1340268 f403334255674ce1c f4036e30c723b1044 fc041de' +
    '6fc0e1aaf3 fc03369b9a5ad2600 fc031107e56b19128|f4040bb3e135abd32',
    'prod|fc02453b48d0a484a f4007a76ed84dc970 f40264c84cd70d158 f4034f9' +
    'da56f08542 f403c930db06a934c f404276e169510510 fc03adcbe5939ae4c f' +
    '4039f3c1c96c5a38 fc03b892de955b6ee fc01c9ace6aab5078 fc015f873177a' +
    '6598 f402c82b7c1340268 f403334255674ce1c f4036e30c723b1044 fc041de' +
    '6fc0e1aaf3 fc03369b9a5ad2600 fc031107e56b19128|f44367c1da3b6e5c9',
    'dist|fc02453b48d0a484a f4007a76ed84dc970 f40264c84cd70d158 f4034f9' +
    'da56f08542 f403c930db06a934c f404276e169510510 fc03adcbe5939ae4c f' +
    '4039f3c1c96c5a38 fc03b892de955b6ee fc01c9ace6aab5078 fc015f873177a' +
    '6598 f402c82b7c1340268 f403334255674ce1c f4036e30c723b1044 fc041de' +
    '6fc0e1aaf3 fc03369b9a5ad2600 fc031107e56b19128/f43b335548f43f576 f' +
    '39b2eaaad4454642 f41265018b18f110e fc1126b7c27316b06 f39b37c9c1e85' +
    'a31a f3c2c39cf9913c140 f411c24f36d0d8b08 f75a1409710f7c132 f3aaab1' +
    'aff640f651 fc1108e21e4c0048e fc12b5f56ab6ea998 fbeceac177563468e f' +
    'c02a9483594887d6 fc000da37975b2880 fba4f31ae64fb15d8 f4020952a3af8' +
    '09cc f14256dff2c87ec72|f75a1409710f7c132',
    'dist|fc02453b48d0a484a f4007a76ed84dc970 f40264c84cd70d158 f4034f9' +
    'da56f08542 f403c930db06a934c f404276e169510510 fc03adcbe5939ae4c f' +
    '4039f3c1c96c5a38 fc03b892de955b6ee fc01c9ace6aab5078 fc015f873177a' +
    '6598 f402c82b7c1340268 f403334255674ce1c f4036e30c723b1044 fc041de' +
    '6fc0e1aaf3 fc03369b9a5ad2600 fc031107e56b19128/f4007a76ed84dc970 f' +
    '40264c84cd70d158 f4034f9da56f08542 f403c930db06a934c f404276e16951' +
    '0510 fc03adcbe5939ae4c f4039f3c1c96c5a38 fc03b892de955b6ee fc01c9a' +
    'ce6aab5078 fc015f873177a6598 f402c82b7c1340268 f403334255674ce1c f' +
    '4036e30c723b1044 fc041de6fc0e1aaf3 fc03369b9a5ad2600 fc031107e56b1' +
    '9128 fc02453b48d0a484a|f405e66330028882f',
    'sumprod|fc02453b48d0a484a f4007a76ed84dc970 f40264c84cd70d158 f403' +
    '4f9da56f08542 f403c930db06a934c f404276e169510510 fc03adcbe5939ae4' +
    'c f4039f3c1c96c5a38 fc03b892de955b6ee fc01c9ace6aab5078 fc015f8731' +
    '77a6598 f402c82b7c1340268 f403334255674ce1c f4036e30c723b1044 fc04' +
    '1de6fc0e1aaf3 fc03369b9a5ad2600 fc031107e56b19128/f43b335548f43f57' +
    '6 f39b2eaaad4454642 f41265018b18f110e fc1126b7c27316b06 f39b37c9c1' +
    'e85a31a f3c2c39cf9913c140 f411c24f36d0d8b08 f75a1409710f7c132 f3aa' +
    'ab1aff640f651 fc1108e21e4c0048e fc12b5f56ab6ea998 fbeceac177563468' +
    'e fc02a9483594887d6 fc000da37975b2880 fba4f31ae64fb15d8 f4020952a3' +
    'af809cc f14256dff2c87ec72|f75ebfbc1f5234c59',
    'sumprod|fc02453b48d0a484a f4007a76ed84dc970 f40264c84cd70d158 f403' +
    '4f9da56f08542 f403c930db06a934c f404276e169510510 fc03adcbe5939ae4' +
    'c f4039f3c1c96c5a38 fc03b892de955b6ee fc01c9ace6aab5078 fc015f8731' +
    '77a6598 f402c82b7c1340268 f403334255674ce1c f4036e30c723b1044 fc04' +
    '1de6fc0e1aaf3 fc03369b9a5ad2600 fc031107e56b19128/fc031107e56b1912' +
    '8 fc03369b9a5ad2600 fc041de6fc0e1aaf3 f4036e30c723b1044 f403334255' +
    '674ce1c f402c82b7c1340268 fc015f873177a6598 fc01c9ace6aab5078 fc03' +
    'b892de955b6ee f4039f3c1c96c5a38 fc03adcbe5939ae4c f404276e16951051' +
    '0 f403c930db06a934c f4034f9da56f08542 f40264c84cd70d158 f4007a76ed' +
    '84dc970 fc02453b48d0a484a|f40a9378ba94875b9',
    'sumprod|fc02453b48d0a484a f4007a76ed84dc970 f40264c84cd70d158 f403' +
    '4f9da56f08542 f403c930db06a934c f404276e169510510 fc03adcbe5939ae4' +
    'c f4039f3c1c96c5a38 fc03b892de955b6ee fc01c9ace6aab5078 fc015f8731' +
    '77a6598 f402c82b7c1340268 f403334255674ce1c f4036e30c723b1044 fc04' +
    '1de6fc0e1aaf3 fc03369b9a5ad2600 fc031107e56b19128/f402453b48d0a484' +
    'a fc007a76ed84dc970 fc0264c84cd70d158 fc034f9da56f08542 fc03c930db' +
    '06a934c fc04276e169510510 f403adcbe5939ae4c fc039f3c1c96c5a38 f403' +
    'b892de955b6ee f401c9ace6aab5078 f4015f873177a6598 fc02c82b7c134026' +
    '8 fc03334255674ce1c fc036e30c723b1044 f4041de6fc0e1aaf3 f403369b9a' +
    '5ad2600 f4031107e56b19128|fc0bfc4416e4ce96e',
    'hypots|f402fb5d2c48b6ab0 f40313b14a765ac74 fc0335105bb22394d fc039' +
    'b9df8580dc36 fc0432fed005c171f f4033c4edb380134c fc02df11092687f94' +
    ' f40295b8ecda722ac fc0006586d51c04a0 fc038522006aebe66 f403ddd111f' +
    'f81610 f40284069bb62d360 f403e35eced330f18 f40399849ee61dc3c fc036' +
    '19190afe8030 f40185e9f5efc0210 fc0273c1b5008782a|f4055ede561d54188',
    'fsum|f402fb5d2c48b6ab0 f40313b14a765ac74 fc0335105bb22394d fc039b9' +
    'df8580dc36 fc0432fed005c171f f4033c4edb380134c fc02df11092687f94 f' +
    '40295b8ecda722ac fc0006586d51c04a0 fc038522006aebe66 f403ddd111ff8' +
    '1610 f40284069bb62d360 f403e35eced330f18 f40399849ee61dc3c fc03619' +
    '190afe8030 f40185e9f5efc0210 fc0273c1b5008782a|f4025e5316c2fe678',
    'prod|f402fb5d2c48b6ab0 f40313b14a765ac74 fc0335105bb22394d fc039b9' +
    'df8580dc36 fc0432fed005c171f f4033c4edb380134c fc02df11092687f94 f' +
    '40295b8ecda722ac fc0006586d51c04a0 fc038522006aebe66 f403ddd111ff8' +
    '1610 f40284069bb62d360 f403e35eced330f18 f40399849ee61dc3c fc03619' +
    '190afe8030 f40185e9f5efc0210 fc0273c1b5008782a|f443722956f76cdd8',
    'dist|f402fb5d2c48b6ab0 f40313b14a765ac74 fc0335105bb22394d fc039b9' +
    'df8580dc36 fc0432fed005c171f f4033c4edb380134c fc02df11092687f94 f' +
    '40295b8ecda722ac fc0006586d51c04a0 fc038522006aebe66 f403ddd111ff8' +
    '1610 f40284069bb62d360 f403e35eced330f18 f40399849ee61dc3c fc03619' +
    '190afe8030 f40185e9f5efc0210 fc0273c1b5008782a/f3c64e8ad112dd0a5 f' +
    '3fff12a30356a3c0 fbc539fdf98f982ef f2ac1af76aac8096c f10cf63bb5134' +
    '1ce7 fc128a3a340203bd8 f40219e177d3e0da0 fc04050d26e7bfab5 f4042b4' +
    '8c231f7692 fe1594e59789a54bf fc12c649af32d3e0c f5952119f00b7ceb6 f' +
    'be108a8d67652c6a fc0290eeab77b1ef6 fc041489e90cffb55 f4038ddc6b3c1' +
    '8630 fc031edb2cd221ac1|f61594e59789a54bf',
    'dist|f402fb5d2c48b6ab0 f40313b14a765ac74 fc0335105bb22394d fc039b9' +
    'df8580dc36 fc0432fed005c171f f4033c4edb380134c fc02df11092687f94 f' +
    '40295b8ecda722ac fc0006586d51c04a0 fc038522006aebe66 f403ddd111ff8' +
    '1610 f40284069bb62d360 f403e35eced330f18 f40399849ee61dc3c fc03619' +
    '190afe8030 f40185e9f5efc0210 fc0273c1b5008782a/f40313b14a765ac74 f' +
    'c0335105bb22394d fc039b9df8580dc36 fc0432fed005c171f f4033c4edb380' +
    '134c fc02df11092687f94 f40295b8ecda722ac fc0006586d51c04a0 fc03852' +
    '2006aebe66 f403ddd111ff81610 f40284069bb62d360 f403e35eced330f18 f' +
    '40399849ee61dc3c fc03619190afe8030 f40185e9f5efc0210 fc0273c1b5008' +
    '782a f402fb5d2c48b6ab0|f405ef6c71e869e27',
    'sumprod|f402fb5d2c48b6ab0 f40313b14a765ac74 fc0335105bb22394d fc03' +
    '9b9df8580dc36 fc0432fed005c171f f4033c4edb380134c fc02df11092687f9' +
    '4 f40295b8ecda722ac fc0006586d51c04a0 fc038522006aebe66 f403ddd111' +
    'ff81610 f40284069bb62d360 f403e35eced330f18 f40399849ee61dc3c fc03' +
    '619190afe8030 f40185e9f5efc0210 fc0273c1b5008782a/f3c64e8ad112dd0a' +
    '5 f3fff12a30356a3c0 fbc539fdf98f982ef f2ac1af76aac8096c f10cf63bb5' +
    '1341ce7 fc128a3a340203bd8 f40219e177d3e0da0 fc04050d26e7bfab5 f404' +
    '2b48c231f7692 fe1594e59789a54bf fc12c649af32d3e0c f5952119f00b7ceb' +
    '6 fbe108a8d67652c6a fc0290eeab77b1ef6 fc041489e90cffb55 f4038ddc6b' +
    '3c18630 fc031edb2cd221ac1|f61a33bb5335b2502',
    'sumprod|f402fb5d2c48b6ab0 f40313b14a765ac74 fc0335105bb22394d fc03' +
    '9b9df8580dc36 fc0432fed005c171f f4033c4edb380134c fc02df11092687f9' +
    '4 f40295b8ecda722ac fc0006586d51c04a0 fc038522006aebe66 f403ddd111' +
    'ff81610 f40284069bb62d360 f403e35eced330f18 f40399849ee61dc3c fc03' +
    '619190afe8030 f40185e9f5efc0210 fc0273c1b5008782a/fc0273c1b5008782' +
    'a f40185e9f5efc0210 fc03619190afe8030 f40399849ee61dc3c f403e35ece' +
    'd330f18 f40284069bb62d360 f403ddd111ff81610 fc038522006aebe66 fc00' +
    '06586d51c04a0 f40295b8ecda722ac fc02df11092687f94 f4033c4edb380134' +
    'c fc0432fed005c171f fc039b9df8580dc36 fc0335105bb22394d f40313b14a' +
    '765ac74 f402fb5d2c48b6ab0|fc0aeff061b3d8509',
    'sumprod|f402fb5d2c48b6ab0 f40313b14a765ac74 fc0335105bb22394d fc03' +
    '9b9df8580dc36 fc0432fed005c171f f4033c4edb380134c fc02df11092687f9' +
    '4 f40295b8ecda722ac fc0006586d51c04a0 fc038522006aebe66 f403ddd111' +
    'ff81610 f40284069bb62d360 f403e35eced330f18 f40399849ee61dc3c fc03' +
    '619190afe8030 f40185e9f5efc0210 fc0273c1b5008782a/fc02fb5d2c48b6ab' +
    '0 fc0313b14a765ac74 f40335105bb22394d f4039b9df8580dc36 f40432fed0' +
    '05c171f fc033c4edb380134c f402df11092687f94 fc0295b8ecda722ac f400' +
    '06586d51c04a0 f4038522006aebe66 fc03ddd111ff81610 fc0284069bb62d36' +
    '0 fc03e35eced330f18 fc0399849ee61dc3c f403619190afe8030 fc0185e9f5' +
    'efc0210 f40273c1b5008782a|fc0be0e4b491a9c89',
    'hypots|ff6e30a15f56a0a18 f72f0af8467c383e6 f33e6922f763284c8 fe734' +
    '0474b23ff25c f7362f5a6a5f2d933 f230fa6f029dcd24c fbecfc5ca2fb10632' +
    ' f95e776570e597104 ff2e162d3c8c6b57e fe2d29d6ee918e35a fe9a44f5736' +
    '278a93 f80000187c537d360 fa3d7ed4460e4e612 f2fa2d6f832fcbeb6 f70db' +
    'e11c9bb9e047 f87d457bac94c7712 f84a2eddeac2fd30a|f76e30a15f56a0a18',
    'fsum|ff6e30a15f56a0a18 f72f0af8467c383e6 f33e6922f763284c8 fe73404' +
    '74b23ff25c f7362f5a6a5f2d933 f230fa6f029dcd24c fbecfc5ca2fb10632 f' +
    '95e776570e597104 ff2e162d3c8c6b57e fe2d29d6ee918e35a fe9a44f573627' +
    '8a93 f80000187c537d360 fa3d7ed4460e4e612 f2fa2d6f832fcbeb6 f70dbe1' +
    '1c9bb9e047 f87d457bac94c7712 f84a2eddeac2fd30a|ff6e30a15f56a0a18',
    'prod|ff6e30a15f56a0a18 f72f0af8467c383e6 f33e6922f763284c8 fe73404' +
    '74b23ff25c f7362f5a6a5f2d933 f230fa6f029dcd24c fbecfc5ca2fb10632 f' +
    '95e776570e597104 ff2e162d3c8c6b57e fe2d29d6ee918e35a fe9a44f573627' +
    '8a93 f80000187c537d360 fa3d7ed4460e4e612 f2fa2d6f832fcbeb6 f70dbe1' +
    '1c9bb9e047 f87d457bac94c7712 f84a2eddeac2fd30a|ffff0000000000000',
    'dist|ff6e30a15f56a0a18 f72f0af8467c383e6 f33e6922f763284c8 fe73404' +
    '74b23ff25c f7362f5a6a5f2d933 f230fa6f029dcd24c fbecfc5ca2fb10632 f' +
    '95e776570e597104 ff2e162d3c8c6b57e fe2d29d6ee918e35a fe9a44f573627' +
    '8a93 f80000187c537d360 fa3d7ed4460e4e612 f2fa2d6f832fcbeb6 f70dbe1' +
    '1c9bb9e047 f87d457bac94c7712 f84a2eddeac2fd30a/fc03c27b15f025068 f' +
    'c10839081d945ef8 f42dd3b5217a7dd8b f40000a8bc5fdae80 f13a2fb3effec' +
    '9f8d fc02aeab698b35dbc f412e4b60c69c6050 fe13687970abf1d28 fc04113' +
    'a2fefee0b6 fbe000a969e166e23 f0f1d8828f4c5ad8d fc0148d540dfdf678 f' +
    '4040ada4fcf8c454 fbfa9489ee3da6ee7 fc0302918ed637f26 f411d15fe85c3' +
    '622c f25875ccbc5549158|f76e30a15f56a0a18',
    'dist|ff6e30a15f56a0a18 f72f0af8467c383e6 f33e6922f763284c8 fe73404' +
    '74b23ff25c f7362f5a6a5f2d933 f230fa6f029dcd24c fbecfc5ca2fb10632 f' +
    '95e776570e597104 ff2e162d3c8c6b57e fe2d29d6ee918e35a fe9a44f573627' +
    '8a93 f80000187c537d360 fa3d7ed4460e4e612 f2fa2d6f832fcbeb6 f70dbe1' +
    '1c9bb9e047 f87d457bac94c7712 f84a2eddeac2fd30a/f72f0af8467c383e6 f' +
    '33e6922f763284c8 fe7340474b23ff25c f7362f5a6a5f2d933 f230fa6f029dc' +
    'd24c fbecfc5ca2fb10632 f95e776570e597104 ff2e162d3c8c6b57e fe2d29d' +
    '6ee918e35a fe9a44f5736278a93 f80000187c537d360 fa3d7ed4460e4e612 f' +
    '2fa2d6f832fcbeb6 f70dbe11c9bb9e047 f87d457bac94c7712 f84a2eddeac2f' +
    'd30a ff6e30a15f56a0a18|f76eaecff8a987cf1',
    'sumprod|ff6e30a15f56a0a18 f72f0af8467c383e6 f33e6922f763284c8 fe73' +
    '40474b23ff25c f7362f5a6a5f2d933 f230fa6f029dcd24c fbecfc5ca2fb1063' +
    '2 f95e776570e597104 ff2e162d3c8c6b57e fe2d29d6ee918e35a fe9a44f573' +
    '6278a93 f80000187c537d360 fa3d7ed4460e4e612 f2fa2d6f832fcbeb6 f70d' +
    'be11c9bb9e047 f87d457bac94c7712 f84a2eddeac2fd30a/fc03c27b15f02506' +
    '8 fc10839081d945ef8 f42dd3b5217a7dd8b f40000a8bc5fdae80 f13a2fb3ef' +
    'fec9f8d fc02aeab698b35dbc f412e4b60c69c6050 fe13687970abf1d28 fc04' +
    '113a2fefee0b6 fbe000a969e166e23 f0f1d8828f4c5ad8d fc0148d540dfdf67' +
    '8 f4040ada4fcf8c454 fbfa9489ee3da6ee7 fc0302918ed637f26 f411d15fe8' +
    '5c3622c f25875ccbc5549158|f7730c07109d0a92a',
    'sumprod|ff6e30a15f56a0a18 f72f0af8467c383e6 f33e6922f763284c8 fe73' +
    '40474b23ff25c f7362f5a6a5f2d933 f230fa6f029dcd24c fbecfc5ca2fb1063' +
    '2 f95e776570e597104 ff2e162d3c8c6b57e fe2d29d6ee918e35a fe9a44f573' +
    '6278a93 f80000187c537d360 fa3d7ed4460e4e612 f2fa2d6f832fcbeb6 f70d' +
    'be11c9bb9e047 f87d457bac94c7712 f84a2eddeac2fd30a/f84a2eddeac2fd30' +
    'a f87d457bac94c7712 f70dbe11c9bb9e047 f2fa2d6f832fcbeb6 fa3d7ed446' +
    '0e4e612 f80000187c537d360 fe9a44f5736278a93 fe2d29d6ee918e35a ff2e' +
    '162d3c8c6b57e f95e776570e597104 fbecfc5ca2fb10632 f230fa6f029dcd24' +
    'c f7362f5a6a5f2d933 fe7340474b23ff25c f33e6922f763284c8 f72f0af846' +
    '7c383e6 ff6e30a15f56a0a18|f7ff0000000000000',
    'sumprod|ff6e30a15f56a0a18 f72f0af8467c383e6 f33e6922f763284c8 fe73' +
    '40474b23ff25c f7362f5a6a5f2d933 f230fa6f029dcd24c fbecfc5ca2fb1063' +
    '2 f95e776570e597104 ff2e162d3c8c6b57e fe2d29d6ee918e35a fe9a44f573' +
    '6278a93 f80000187c537d360 fa3d7ed4460e4e612 f2fa2d6f832fcbeb6 f70d' +
    'be11c9bb9e047 f87d457bac94c7712 f84a2eddeac2fd30a/f76e30a15f56a0a1' +
    '8 ff2f0af8467c383e6 fb3e6922f763284c8 f67340474b23ff25c ff362f5a6a' +
    '5f2d933 fa30fa6f029dcd24c f3ecfc5ca2fb10632 f15e776570e597104 f72e' +
    '162d3c8c6b57e f62d29d6ee918e35a f69a44f5736278a93 f00000187c537d36' +
    '0 f23d7ed4460e4e612 fafa2d6f832fcbeb6 ff0dbe11c9bb9e047 f07d457bac' +
    '94c7712 f04a2eddeac2fd30a|ffff0000000000000',
    'hypots|fab93a2595f78e47a f3f77e2e72eb79d14 f6cdc50b278ce71b5 f5c01' +
    '528521ad6ec1 f1b2b0756eb7ecbc1 fac75992932271655 f65c3de702aba8189' +
    ' f69a769e33a8cf480 fcfc7400a330cf6ef f539c568b1f8203a0 feb1ed0bd37' +
    'bbb2f5 fec71dd917ccb952f fa37985f845b009df f93d31af6f48bcfee ff467' +
    '80b88cd14daa f37b2598a2e3774a0 f5d72a60fc9b5bd42|f746780b88cd14daa',
    'fsum|fab93a2595f78e47a f3f77e2e72eb79d14 f6cdc50b278ce71b5 f5c0152' +
    '8521ad6ec1 f1b2b0756eb7ecbc1 fac75992932271655 f65c3de702aba8189 f' +
    '69a769e33a8cf480 fcfc7400a330cf6ef f539c568b1f8203a0 feb1ed0bd37bb' +
    'b2f5 fec71dd917ccb952f fa37985f845b009df f93d31af6f48bcfee ff46780' +
    'b88cd14daa f37b2598a2e3774a0 f5d72a60fc9b5bd42|ff46780b88cd14daa',
    'prod|fab93a2595f78e47a f3f77e2e72eb79d14 f6cdc50b278ce71b5 f5c0152' +
    '8521ad6ec1 f1b2b0756eb7ecbc1 fac75992932271655 f65c3de702aba8189 f' +
    '69a769e33a8cf480 fcfc7400a330cf6ef f539c568b1f8203a0 feb1ed0bd37bb' +
    'b2f5 fec71dd917ccb952f fa37985f845b009df f93d31af6f48bcfee ff46780' +
    'b88cd14daa f37b2598a2e3774a0 f5d72a60fc9b5bd42|f7ff0000000000000',
    'dist|fab93a2595f78e47a f3f77e2e72eb79d14 f6cdc50b278ce71b5 f5c0152' +
    '8521ad6ec1 f1b2b0756eb7ecbc1 fac75992932271655 f65c3de702aba8189 f' +
    '69a769e33a8cf480 fcfc7400a330cf6ef f539c568b1f8203a0 feb1ed0bd37bb' +
    'b2f5 fec71dd917ccb952f fa37985f845b009df f93d31af6f48bcfee ff46780' +
    'b88cd14daa f37b2598a2e3774a0 f5d72a60fc9b5bd42/fc02ed75dee47dbe0 f' +
    '28dadd0437327611 fc02bbc242546cbd6 f6fed2b2c90ccb8e5 f40adf3392c47' +
    'f200 f9a6249a4778f3649 fc013c7a162de1dc0 f3c35d720f5f3574c f412b0a' +
    'feb0a96fa4 f3fb74cbf47435200 fbe4138b7eb583f9f fff252fc93ded189c f' +
    '4030fe11dcca8416 f411ea70718f3a974 fc033e2b1e4ee9efc fba82ed9c8b8e' +
    '8dbb f2134cecc75148f56|f7f252fc93ded189c',
    'dist|fab93a2595f78e47a f3f77e2e72eb79d14 f6cdc50b278ce71b5 f5c0152' +
    '8521ad6ec1 f1b2b0756eb7ecbc1 fac75992932271655 f65c3de702aba8189 f' +
    '69a769e33a8cf480 fcfc7400a330cf6ef f539c568b1f8203a0 feb1ed0bd37bb' +
    'b2f5 fec71dd917ccb952f fa37985f845b009df f93d31af6f48bcfee ff46780' +
    'b88cd14daa f37b2598a2e3774a0 f5d72a60fc9b5bd42/f3f77e2e72eb79d14 f' +
    '6cdc50b278ce71b5 f5c01528521ad6ec1 f1b2b0756eb7ecbc1 fac7599293227' +
    '1655 f65c3de702aba8189 f69a769e33a8cf480 fcfc7400a330cf6ef f539c56' +
    '8b1f8203a0 feb1ed0bd37bbb2f5 fec71dd917ccb952f fa37985f845b009df f' +
    '93d31af6f48bcfee ff46780b88cd14daa f37b2598a2e3774a0 f5d72a60fc9b5' +
    'bd42 fab93a2595f78e47a|f74709e76d266f23b',
    'sumprod|fab93a2595f78e47a f3f77e2e72eb79d14 f6cdc50b278ce71b5 f5c0' +
    '1528521ad6ec1 f1b2b0756eb7ecbc1 fac75992932271655 f65c3de702aba818' +
    '9 f69a769e33a8cf480 fcfc7400a330cf6ef f539c568b1f8203a0 feb1ed0bd3' +
    '7bbb2f5 fec71dd917ccb952f fa37985f845b009df f93d31af6f48bcfee ff46' +
    '780b88cd14daa f37b2598a2e3774a0 f5d72a60fc9b5bd42/fc02ed75dee47dbe' +
    '0 f28dadd0437327611 fc02bbc242546cbd6 f6fed2b2c90ccb8e5 f40adf3392' +
    'c47f200 f9a6249a4778f3649 fc013c7a162de1dc0 f3c35d720f5f3574c f412' +
    'b0afeb0a96fa4 f3fb74cbf47435200 fbe4138b7eb583f9f fff252fc93ded189' +
    'c f4030fe11dcca8416 f411ea70718f3a974 fc033e2b1e4ee9efc fba82ed9c8' +
    'b8e8dbb f2134cecc75148f56|f7ff0000000000000',
    'sumprod|fab93a2595f78e47a f3f77e2e72eb79d14 f6cdc50b278ce71b5 f5c0' +
    '1528521ad6ec1 f1b2b0756eb7ecbc1 fac75992932271655 f65c3de702aba818' +
    '9 f69a769e33a8cf480 fcfc7400a330cf6ef f539c568b1f8203a0 feb1ed0bd3' +
    '7bbb2f5 fec71dd917ccb952f fa37985f845b009df f93d31af6f48bcfee ff46' +
    '780b88cd14daa f37b2598a2e3774a0 f5d72a60fc9b5bd42/f5d72a60fc9b5bd4' +
    '2 f37b2598a2e3774a0 ff46780b88cd14daa f93d31af6f48bcfee fa37985f84' +
    '5b009df fec71dd917ccb952f feb1ed0bd37bbb2f5 f539c568b1f8203a0 fcfc' +
    '7400a330cf6ef f69a769e33a8cf480 f65c3de702aba8189 fac7599293227165' +
    '5 f1b2b0756eb7ecbc1 f5c01528521ad6ec1 f6cdc50b278ce71b5 f3f77e2e72' +
    'eb79d14 fab93a2595f78e47a|ffff0000000000000',
    'sumprod|fab93a2595f78e47a f3f77e2e72eb79d14 f6cdc50b278ce71b5 f5c0' +
    '1528521ad6ec1 f1b2b0756eb7ecbc1 fac75992932271655 f65c3de702aba818' +
    '9 f69a769e33a8cf480 fcfc7400a330cf6ef f539c568b1f8203a0 feb1ed0bd3' +
    '7bbb2f5 fec71dd917ccb952f fa37985f845b009df f93d31af6f48bcfee ff46' +
    '780b88cd14daa f37b2598a2e3774a0 f5d72a60fc9b5bd42/f2b93a2595f78e47' +
    'a fbf77e2e72eb79d14 fecdc50b278ce71b5 fdc01528521ad6ec1 f9b2b0756e' +
    'b7ecbc1 f2c75992932271655 fe5c3de702aba8189 fe9a769e33a8cf480 f4fc' +
    '7400a330cf6ef fd39c568b1f8203a0 f6b1ed0bd37bbb2f5 f6c71dd917ccb952' +
    'f f237985f845b009df f13d31af6f48bcfee f746780b88cd14daa fb7b2598a2' +
    'e3774a0 fdd72a60fc9b5bd42|ffff0000000000000',
    'hypots|f580440958192facc f6e25a303c3e924f7 f3ec51da6794f398e f99e4' +
    '2b0ea8db4a89 fee64feb0559b736a fddff0eac3c8a4011 f306250e297000573' +
    ' f85d07fcc84aef689 ff44bd2669e72f8e3 fb223248a2a6db1f4 f57b3512289' +
    '768441 f6b90fb45e6d88662 f35db46885aaad988 f15d847f09c371893 f91b0' +
    '5c90f20737fa f2ce03f1e95f2578f f0365f2e66a1fb5f5|f744bd2669e72f8e3',
    'fsum|f580440958192facc f6e25a303c3e924f7 f3ec51da6794f398e f99e42b' +
    '0ea8db4a89 fee64feb0559b736a fddff0eac3c8a4011 f306250e297000573 f' +
    '85d07fcc84aef689 ff44bd2669e72f8e3 fb223248a2a6db1f4 f57b351228976' +
    '8441 f6b90fb45e6d88662 f35db46885aaad988 f15d847f09c371893 f91b05c' +
    '90f20737fa f2ce03f1e95f2578f f0365f2e66a1fb5f5|ff44bd2669e72f8e3',
    'prod|f580440958192facc f6e25a303c3e924f7 f3ec51da6794f398e f99e42b' +
    '0ea8db4a89 fee64feb0559b736a fddff0eac3c8a4011 f306250e297000573 f' +
    '85d07fcc84aef689 ff44bd2669e72f8e3 fb223248a2a6db1f4 f57b351228976' +
    '8441 f6b90fb45e6d88662 f35db46885aaad988 f15d847f09c371893 f91b05c' +
    '90f20737fa f2ce03f1e95f2578f f0365f2e66a1fb5f5|ffff0000000000000',
    'dist|f580440958192facc f6e25a303c3e924f7 f3ec51da6794f398e f99e42b' +
    '0ea8db4a89 fee64feb0559b736a fddff0eac3c8a4011 f306250e297000573 f' +
    '85d07fcc84aef689 ff44bd2669e72f8e3 fb223248a2a6db1f4 f57b351228976' +
    '8441 f6b90fb45e6d88662 f35db46885aaad988 f15d847f09c371893 f91b05c' +
    '90f20737fa f2ce03f1e95f2578f f0365f2e66a1fb5f5/f404313f14f42dee8 f' +
    '40fb8751f50d3db0 fbcce200fb95ccc5d fa6f522f73d7f763b fc03f0d6083a5' +
    'cd7e fc124718ed7ab6756 f411440eb67ce9f28 fbcb5dc2bc4d76ee4 fba49b3' +
    '5339072113 fc02ba5ac63ecd3f0 fc0097b2d6952efb0 f402ec2bff76eff30 f' +
    'c0294976e7117320 fc116b4138bc50cba fc04396d67d184aef f4023bfdd2169' +
    'cb1c fc10a681793ebdfb4|f744bd2669e72f8e3',
    'dist|f580440958192facc f6e25a303c3e924f7 f3ec51da6794f398e f99e42b' +
    '0ea8db4a89 fee64feb0559b736a fddff0eac3c8a4011 f306250e297000573 f' +
    '85d07fcc84aef689 ff44bd2669e72f8e3 fb223248a2a6db1f4 f57b351228976' +
    '8441 f6b90fb45e6d88662 f35db46885aaad988 f15d847f09c371893 f91b05c' +
    '90f20737fa f2ce03f1e95f2578f f0365f2e66a1fb5f5/f6e25a303c3e924f7 f' +
    '3ec51da6794f398e f99e42b0ea8db4a89 fee64feb0559b736a fddff0eac3c8a' +
    '4011 f306250e297000573 f85d07fcc84aef689 ff44bd2669e72f8e3 fb22324' +
    '8a2a6db1f4 f57b3512289768441 f6b90fb45e6d88662 f35db46885aaad988 f' +
    '15d847f09c371893 f91b05c90f20737fa f2ce03f1e95f2578f f0365f2e66a1f' +
    'b5f5 f580440958192facc|f7453ac4c45ff3e6e',
    'sumprod|f580440958192facc f6e25a303c3e924f7 f3ec51da6794f398e f99e' +
    '42b0ea8db4a89 fee64feb0559b736a fddff0eac3c8a4011 f306250e29700057' +
    '3 f85d07fcc84aef689 ff44bd2669e72f8e3 fb223248a2a6db1f4 f57b351228' +
    '9768441 f6b90fb45e6d88662 f35db46885aaad988 f15d847f09c371893 f91b' +
    '05c90f20737fa f2ce03f1e95f2578f f0365f2e66a1fb5f5/f404313f14f42dee' +
    '8 f40fb8751f50d3db0 fbcce200fb95ccc5d fa6f522f73d7f763b fc03f0d608' +
    '3a5cd7e fc124718ed7ab6756 f411440eb67ce9f28 fbcb5dc2bc4d76ee4 fba4' +
    '9b35339072113 fc02ba5ac63ecd3f0 fc0097b2d6952efb0 f402ec2bff76eff3' +
    '0 fc0294976e7117320 fc116b4138bc50cba fc04396d67d184aef f4023bfdd2' +
    '169cb1c fc10a681793ebdfb4|f6f32bc95f5d958dd',
    'sumprod|f580440958192facc f6e25a303c3e924f7 f3ec51da6794f398e f99e' +
    '42b0ea8db4a89 fee64feb0559b736a fddff0eac3c8a4011 f306250e29700057' +
    '3 f85d07fcc84aef689 ff44bd2669e72f8e3 fb223248a2a6db1f4 f57b351228' +
    '9768441 f6b90fb45e6d88662 f35db46885aaad988 f15d847f09c371893 f91b' +
    '05c90f20737fa f2ce03f1e95f2578f f0365f2e66a1fb5f5/f0365f2e66a1fb5f' +
    '5 f2ce03f1e95f2578f f91b05c90f20737fa f15d847f09c371893 f35db46885' +
    'aaad988 f6b90fb45e6d88662 f57b3512289768441 fb223248a2a6db1f4 ff44' +
    'bd2669e72f8e3 f85d07fcc84aef689 f306250e297000573 fddff0eac3c8a401' +
    '1 fee64feb0559b736a f99e42b0ea8db4a89 f3ec51da6794f398e f6e25a303c' +
    '3e924f7 f580440958192facc|nan',
    'sumprod|f580440958192facc f6e25a303c3e924f7 f3ec51da6794f398e f99e' +
    '42b0ea8db4a89 fee64feb0559b736a fddff0eac3c8a4011 f306250e29700057' +
    '3 f85d07fcc84aef689 ff44bd2669e72f8e3 fb223248a2a6db1f4 f57b351228' +
    '9768441 f6b90fb45e6d88662 f35db46885aaad988 f15d847f09c371893 f91b' +
    '05c90f20737fa f2ce03f1e95f2578f f0365f2e66a1fb5f5/fd80440958192fac' +
    'c fee25a303c3e924f7 fbec51da6794f398e f19e42b0ea8db4a89 f6e64feb05' +
    '59b736a f5dff0eac3c8a4011 fb06250e297000573 f05d07fcc84aef689 f744' +
    'bd2669e72f8e3 f3223248a2a6db1f4 fd7b3512289768441 feb90fb45e6d8866' +
    '2 fb5db46885aaad988 f95d847f09c371893 f11b05c90f20737fa face03f1e9' +
    '5f2578f f8365f2e66a1fb5f5|ffff0000000000000',
    'hypots|f3798b44e1855168e f3f6d6e5ad2453dee fe5673f8e1ec4b3df ff7c0' +
    'ba4b32208b06 f989a0d87bbc552e1 fcc8487f4c0edc774 f67621a50b19dd0c6' +
    ' f80001d4f42e484bf f678435c0d9e5b433 f1d68641d2e3e313a f77f0c94a06' +
    'e26ae4 f18a9fa8cd93755d2 f41c210b6b4b580a1 f5f542ce7767eaba2 f2146' +
    'b08d76f1620f f3c34a82305cf6bb6 f968e1a022579b486|f77f0ea7fe048db14',
    'fsum|f3798b44e1855168e f3f6d6e5ad2453dee fe5673f8e1ec4b3df ff7c0ba' +
    '4b32208b06 f989a0d87bbc552e1 fcc8487f4c0edc774 f67621a50b19dd0c6 f' +
    '80001d4f42e484bf f678435c0d9e5b433 f1d68641d2e3e313a f77f0c94a06e2' +
    '6ae4 f18a9fa8cd93755d2 f41c210b6b4b580a1 f5f542ce7767eaba2 f2146b0' +
    '8d76f1620f f3c34a82305cf6bb6 f968e1a022579b486|f77ed6401413cb307',
    'prod|f3798b44e1855168e f3f6d6e5ad2453dee fe5673f8e1ec4b3df ff7c0ba' +
    '4b32208b06 f989a0d87bbc552e1 fcc8487f4c0edc774 f67621a50b19dd0c6 f' +
    '80001d4f42e484bf f678435c0d9e5b433 f1d68641d2e3e313a f77f0c94a06e2' +
    '6ae4 f18a9fa8cd93755d2 f41c210b6b4b580a1 f5f542ce7767eaba2 f2146b0' +
    '8d76f1620f f3c34a82305cf6bb6 f968e1a022579b486|f7ff0000000000000',
    'dist|f3798b44e1855168e f3f6d6e5ad2453dee fe5673f8e1ec4b3df ff7c0ba' +
    '4b32208b06 f989a0d87bbc552e1 fcc8487f4c0edc774 f67621a50b19dd0c6 f' +
    '80001d4f42e484bf f678435c0d9e5b433 f1d68641d2e3e313a f77f0c94a06e2' +
    '6ae4 f18a9fa8cd93755d2 f41c210b6b4b580a1 f5f542ce7767eaba2 f2146b0' +
    '8d76f1620f f3c34a82305cf6bb6 f968e1a022579b486/facca0bdc75baa829 f' +
    '0542857473110967 fc12358df84866475 fbf4ffee2bdf8e3aa f467109810bd4' +
    '5519 f62a63d1ac971a557 fc0234e30325eb358 fb9988864f5efa8d7 f402352' +
    'b74d295438 f4018496db73af300 f240fb5696b2ddbce f40f2e112648b9020 f' +
    'c03a24ce8a712a40 fd8d6eedadb9abf1a f3c263d00b8f01eed f4020e56f0686' +
    '6e68 fbd2d8adcd1476d0d|f77f0ea7fe048db14',
    'dist|f3798b44e1855168e f3f6d6e5ad2453dee fe5673f8e1ec4b3df ff7c0ba' +
    '4b32208b06 f989a0d87bbc552e1 fcc8487f4c0edc774 f67621a50b19dd0c6 f' +
    '80001d4f42e484bf f678435c0d9e5b433 f1d68641d2e3e313a f77f0c94a06e2' +
    '6ae4 f18a9fa8cd93755d2 f41c210b6b4b580a1 f5f542ce7767eaba2 f2146b0' +
    '8d76f1620f f3c34a82305cf6bb6 f968e1a022579b486/f3f6d6e5ad2453dee f' +
    'e5673f8e1ec4b3df ff7c0ba4b32208b06 f989a0d87bbc552e1 fcc8487f4c0ed' +
    'c774 f67621a50b19dd0c6 f80001d4f42e484bf f678435c0d9e5b433 f1d6864' +
    '1d2e3e313a f77f0c94a06e26ae4 f18a9fa8cd93755d2 f41c210b6b4b580a1 f' +
    '5f542ce7767eaba2 f2146b08d76f1620f f3c34a82305cf6bb6 f968e1a022579' +
    'b486 f3798b44e1855168e|f77f7ec404b33405f',
    'sumprod|f3798b44e1855168e f3f6d6e5ad2453dee fe5673f8e1ec4b3df ff7c' +
    '0ba4b32208b06 f989a0d87bbc552e1 fcc8487f4c0edc774 f67621a50b19dd0c' +
    '6 f80001d4f42e484bf f678435c0d9e5b433 f1d68641d2e3e313a f77f0c94a0' +
    '6e26ae4 f18a9fa8cd93755d2 f41c210b6b4b580a1 f5f542ce7767eaba2 f214' +
    '6b08d76f1620f f3c34a82305cf6bb6 f968e1a022579b486/facca0bdc75baa82' +
    '9 f0542857473110967 fc12358df84866475 fbf4ffee2bdf8e3aa f467109810' +
    'bd45519 f62a63d1ac971a557 fc0234e30325eb358 fb9988864f5efa8d7 f402' +
    '352b74d295438 f4018496db73af300 f240fb5696b2ddbce f40f2e112648b902' +
    '0 fc03a24ce8a712a40 fd8d6eedadb9abf1a f3c263d00b8f01eed f4020e56f0' +
    '6866e68 fbd2d8adcd1476d0d|ff83ceae5d1d12dd1',
    'sumprod|f3798b44e1855168e f3f6d6e5ad2453dee fe5673f8e1ec4b3df ff7c' +
    '0ba4b32208b06 f989a0d87bbc552e1 fcc8487f4c0edc774 f67621a50b19dd0c' +
    '6 f80001d4f42e484bf f678435c0d9e5b433 f1d68641d2e3e313a f77f0c94a0' +
    '6e26ae4 f18a9fa8cd93755d2 f41c210b6b4b580a1 f5f542ce7767eaba2 f214' +
    '6b08d76f1620f f3c34a82305cf6bb6 f968e1a022579b486/f968e1a022579b48' +
    '6 f3c34a82305cf6bb6 f2146b08d76f1620f f5f542ce7767eaba2 f41c210b6b' +
    '4b580a1 f18a9fa8cd93755d2 f77f0c94a06e26ae4 f1d68641d2e3e313a f678' +
    '435c0d9e5b433 f80001d4f42e484bf f67621a50b19dd0c6 fcc8487f4c0edc77' +
    '4 f989a0d87bbc552e1 ff7c0ba4b32208b06 fe5673f8e1ec4b3df f3f6d6e5ad' +
    '2453dee f3798b44e1855168e|nan',
    'sumprod|f3798b44e1855168e f3f6d6e5ad2453dee fe5673f8e1ec4b3df ff7c' +
    '0ba4b32208b06 f989a0d87bbc552e1 fcc8487f4c0edc774 f67621a50b19dd0c' +
    '6 f80001d4f42e484bf f678435c0d9e5b433 f1d68641d2e3e313a f77f0c94a0' +
    '6e26ae4 f18a9fa8cd93755d2 f41c210b6b4b580a1 f5f542ce7767eaba2 f214' +
    '6b08d76f1620f f3c34a82305cf6bb6 f968e1a022579b486/fb798b44e1855168' +
    'e fbf6d6e5ad2453dee f65673f8e1ec4b3df f77c0ba4b32208b06 f189a0d87b' +
    'bc552e1 f4c8487f4c0edc774 fe7621a50b19dd0c6 f00001d4f42e484bf fe78' +
    '435c0d9e5b433 f9d68641d2e3e313a ff7f0c94a06e26ae4 f98a9fa8cd93755d' +
    '2 fc1c210b6b4b580a1 fdf542ce7767eaba2 fa146b08d76f1620f fbc34a8230' +
    '5cf6bb6 f168e1a022579b486|ffff0000000000000',
    'hypots|f3a56461bf6e45838 f3a9063cccee210db fbb9245d7e17595dd f3e5d' +
    '8c98197fa6f3 fbf0d1a1030b40811 f3dd8acda3533b383 fbf79b436b57926e4' +
    ' f3cbd7da81c34d778 fbf98791724704d4d fbea00b4bc97370d0 fbd4f3dfc52' +
    'ed964e f3a4c4414eae738f2 f3d2e2b7525198e79 f3ce7207deb1196cb fbc30' +
    '54b781b37f78 fbaa20126ae82e390 fbcf98d9041a1b646|f3f994d7b56136c69',
    'fsum|f3a56461bf6e45838 f3a9063cccee210db fbb9245d7e17595dd f3e5d8c' +
    '98197fa6f3 fbf0d1a1030b40811 f3dd8acda3533b383 fbf79b436b57926e4 f' +
    '3cbd7da81c34d778 fbf98791724704d4d fbea00b4bc97370d0 fbd4f3dfc52ed' +
    '964e f3a4c4414eae738f2 f3d2e2b7525198e79 f3ce7207deb1196cb fbc3054' +
    'b781b37f78 fbaa20126ae82e390 fbcf98d9041a1b646|fbf9ef4d0162af558',
    'prod|f3a56461bf6e45838 f3a9063cccee210db fbb9245d7e17595dd f3e5d8c' +
    '98197fa6f3 fbf0d1a1030b40811 f3dd8acda3533b383 fbf79b436b57926e4 f' +
    '3cbd7da81c34d778 fbf98791724704d4d fbea00b4bc97370d0 fbd4f3dfc52ed' +
    '964e f3a4c4414eae738f2 f3d2e2b7525198e79 f3ce7207deb1196cb fbc3054' +
    'b781b37f78 fbaa20126ae82e390 fbcf98d9041a1b646|f8cb4a6876d773858',
    'dist|f3a56461bf6e45838 f3a9063cccee210db fbb9245d7e17595dd f3e5d8c' +
    '98197fa6f3 fbf0d1a1030b40811 f3dd8acda3533b383 fbf79b436b57926e4 f' +
    '3cbd7da81c34d778 fbf98791724704d4d fbea00b4bc97370d0 fbd4f3dfc52ed' +
    '964e f3a4c4414eae738f2 f3d2e2b7525198e79 f3ce7207deb1196cb fbc3054' +
    'b781b37f78 fbaa20126ae82e390 fbcf98d9041a1b646/f403186b981c407f8 f' +
    '3d58737792f2228d f671e7220fd2673ba fc00351c984362a70 fc04163fc30b4' +
    '638a fbc4e71442f916759 f3ff43cff311b4680 f4123274e075db4d4 f404327' +
    'f040b2fa50 f9ef6094759b16f2b f40f059533ef80560 fc02fd26feea891d4 f' +
    '4125e5054d2e1598 f4041c084ec832072 fc03e11e50f6f0e86 f412da3400e8f' +
    '42f2 f01a23b404f816f95|f671e7220fd2673ba',
    'dist|f3a56461bf6e45838 f3a9063cccee210db fbb9245d7e17595dd f3e5d8c' +
    '98197fa6f3 fbf0d1a1030b40811 f3dd8acda3533b383 fbf79b436b57926e4 f' +
    '3cbd7da81c34d778 fbf98791724704d4d fbea00b4bc97370d0 fbd4f3dfc52ed' +
    '964e f3a4c4414eae738f2 f3d2e2b7525198e79 f3ce7207deb1196cb fbc3054' +
    'b781b37f78 fbaa20126ae82e390 fbcf98d9041a1b646/f3a9063cccee210db f' +
    'bb9245d7e17595dd f3e5d8c98197fa6f3 fbf0d1a1030b40811 f3dd8acda3533' +
    'b383 fbf79b436b57926e4 f3cbd7da81c34d778 fbf98791724704d4d fbea00b' +
    '4bc97370d0 fbd4f3dfc52ed964e f3a4c4414eae738f2 f3d2e2b7525198e79 f' +
    '3ce7207deb1196cb fbc3054b781b37f78 fbaa20126ae82e390 fbcf98d9041a1' +
    'b646 f3a56461bf6e45838|f3fa1e43a7ae79235',
    'sumprod|f3a56461bf6e45838 f3a9063cccee210db fbb9245d7e17595dd f3e5' +
    'd8c98197fa6f3 fbf0d1a1030b40811 f3dd8acda3533b383 fbf79b436b57926e' +
    '4 f3cbd7da81c34d778 fbf98791724704d4d fbea00b4bc97370d0 fbd4f3dfc5' +
    '2ed964e f3a4c4414eae738f2 f3d2e2b7525198e79 f3ce7207deb1196cb fbc3' +
    '054b781b37f78 fbaa20126ae82e390 fbcf98d9041a1b646/f403186b981c407f' +
    '8 f3d58737792f2228d f671e7220fd2673ba fc00351c984362a70 fc04163fc3' +
    '0b4638a fbc4e71442f916759 f3ff43cff311b4680 f4123274e075db4d4 f404' +
    '327f040b2fa50 f9ef6094759b16f2b f40f059533ef80560 fc02fd26feea891d' +
    '4 f4125e5054d2e1598 f4041c084ec832072 fc03e11e50f6f0e86 f412da3400' +
    'e8f42f2 f01a23b404f816f95|fe2c162a60ad778af',
    'sumprod|f3a56461bf6e45838 f3a9063cccee210db fbb9245d7e17595dd f3e5' +
    'd8c98197fa6f3 fbf0d1a1030b40811 f3dd8acda3533b383 fbf79b436b57926e' +
    '4 f3cbd7da81c34d778 fbf98791724704d4d fbea00b4bc97370d0 fbd4f3dfc5' +
    '2ed964e f3a4c4414eae738f2 f3d2e2b7525198e79 f3ce7207deb1196cb fbc3' +
    '054b781b37f78 fbaa20126ae82e390 fbcf98d9041a1b646/fbcf98d9041a1b64' +
    '6 fbaa20126ae82e390 fbc3054b781b37f78 f3ce7207deb1196cb f3d2e2b752' +
    '5198e79 f3a4c4414eae738f2 fbd4f3dfc52ed964e fbea00b4bc97370d0 fbf9' +
    '8791724704d4d f3cbd7da81c34d778 fbf79b436b57926e4 f3dd8acda3533b38' +
    '3 fbf0d1a1030b40811 f3e5d8c98197fa6f3 fbb9245d7e17595dd f3a9063ccc' +
    'ee210db f3a56461bf6e45838|f3f42b76cedbd25f2',
    'sumprod|f3a56461bf6e45838 f3a9063cccee210db fbb9245d7e17595dd f3e5' +
    'd8c98197fa6f3 fbf0d1a1030b40811 f3dd8acda3533b383 fbf79b436b57926e' +
    '4 f3cbd7da81c34d778 fbf98791724704d4d fbea00b4bc97370d0 fbd4f3dfc5' +
    '2ed964e f3a4c4414eae738f2 f3d2e2b7525198e79 f3ce7207deb1196cb fbc3' +
    '054b781b37f78 fbaa20126ae82e390 fbcf98d9041a1b646/fba56461bf6e4583' +
    '8 fba9063cccee210db f3b9245d7e17595dd fbe5d8c98197fa6f3 f3f0d1a103' +
    '0b40811 fbdd8acda3533b383 f3f79b436b57926e4 fbcbd7da81c34d778 f3f9' +
    '8791724704d4d f3ea00b4bc97370d0 f3d4f3dfc52ed964e fba4c4414eae738f' +
    '2 fbd2e2b7525198e79 fbce7207deb1196cb f3c3054b781b37f78 f3aa20126a' +
    'e82e390 f3cf98d9041a1b646|fbf4401cc51e7f57a',
    'hypots|fbedda1102446e741 f3e023a88f8d5c6f2 fbed18dcb79fe7ba1 f3b1b' +
    '89b439e2f8ba f3fb55376989ddfd4 fbadb59c59044c26b fbb2063011baaa4f0' +
    ' f39b2d0b62e5d0914 f3af1b66e6090fd0e fbe64293a98f23aa6 fba77188871' +
    'cc8b07 f39b720c58cddaf18 f3f7e0a099a5df41c f3f7675d12f2f9b7b fbd00' +
    '6e85109e14ee fbcb73b950a83b9f2 fbf841ba9f7bd7de5|f3fb599e95f7fc7c1',
    'fsum|fbedda1102446e741 f3e023a88f8d5c6f2 fbed18dcb79fe7ba1 f3b1b89' +
    'b439e2f8ba f3fb55376989ddfd4 fbadb59c59044c26b fbb2063011baaa4f0 f' +
    '39b2d0b62e5d0914 f3af1b66e6090fd0e fbe64293a98f23aa6 fba77188871cc' +
    '8b07 f39b720c58cddaf18 f3f7e0a099a5df41c f3f7675d12f2f9b7b fbd006e' +
    '85109e14ee fbcb73b950a83b9f2 fbf841ba9f7bd7de5|f3fb61741abce0a2e',
    'prod|fbedda1102446e741 f3e023a88f8d5c6f2 fbed18dcb79fe7ba1 f3b1b89' +
    'b439e2f8ba f3fb55376989ddfd4 fbadb59c59044c26b fbb2063011baaa4f0 f' +
    '39b2d0b62e5d0914 f3af1b66e6090fd0e fbe64293a98f23aa6 fba77188871cc' +
    '8b07 f39b720c58cddaf18 f3f7e0a099a5df41c f3f7675d12f2f9b7b fbd006e' +
    '85109e14ee fbcb73b950a83b9f2 fbf841ba9f7bd7de5|f8cf3a52359107630',
    'dist|fbedda1102446e741 f3e023a88f8d5c6f2 fbed18dcb79fe7ba1 f3b1b89' +
    'b439e2f8ba f3fb55376989ddfd4 fbadb59c59044c26b fbb2063011baaa4f0 f' +
    '39b2d0b62e5d0914 f3af1b66e6090fd0e fbe64293a98f23aa6 fba77188871cc' +
    '8b07 f39b720c58cddaf18 f3f7e0a099a5df41c f3f7675d12f2f9b7b fbd006e' +
    '85109e14ee fbcb73b950a83b9f2 fbf841ba9f7bd7de5/fbda1ba345ea081a2 f' +
    '4129ca7315dcc53e f412646374afb1b5c f9a233ac7dfefa35a f3b92d73c70d8' +
    'f218 fc03db4673dfdc8a2 f411da3079f957568 fc12a9da03f98db63 f403af6' +
    'fe74c25f74 fbeab4c6b01f30ec0 f41077119ac5981c8 fc01e207e26946bf0 f' +
    '3f9e48c456433160 faa37b4bbecd60f84 fc0391189c9ebf933 f24a1f58ed7f3' +
    'fbc4 fc129e0be2687f87c|f413a6d04be15b211',
    'dist|fbedda1102446e741 f3e023a88f8d5c6f2 fbed18dcb79fe7ba1 f3b1b89' +
    'b439e2f8ba f3fb55376989ddfd4 fbadb59c59044c26b fbb2063011baaa4f0 f' +
    '39b2d0b62e5d0914 f3af1b66e6090fd0e fbe64293a98f23aa6 fba77188871cc' +
    '8b07 f39b720c58cddaf18 f3f7e0a099a5df41c f3f7675d12f2f9b7b fbd006e' +
    '85109e14ee fbcb73b950a83b9f2 fbf841ba9f7bd7de5/f3e023a88f8d5c6f2 f' +
    'bed18dcb79fe7ba1 f3b1b89b439e2f8ba f3fb55376989ddfd4 fbadb59c59044' +
    'c26b fbb2063011baaa4f0 f39b2d0b62e5d0914 f3af1b66e6090fd0e fbe6429' +
    '3a98f23aa6 fba77188871cc8b07 f39b720c58cddaf18 f3f7e0a099a5df41c f' +
    '3f7675d12f2f9b7b fbd006e85109e14ee fbcb73b950a83b9f2 fbf841ba9f7bd' +
    '7de5 fbedda1102446e741|f3fbe765227f29039',
    'sumprod|fbedda1102446e741 f3e023a88f8d5c6f2 fbed18dcb79fe7ba1 f3b1' +
    'b89b439e2f8ba f3fb55376989ddfd4 fbadb59c59044c26b fbb2063011baaa4f' +
    '0 f39b2d0b62e5d0914 f3af1b66e6090fd0e fbe64293a98f23aa6 fba7718887' +
    '1cc8b07 f39b720c58cddaf18 f3f7e0a099a5df41c f3f7675d12f2f9b7b fbd0' +
    '06e85109e14ee fbcb73b950a83b9f2 fbf841ba9f7bd7de5/fbda1ba345ea081a' +
    '2 f4129ca7315dcc53e f412646374afb1b5c f9a233ac7dfefa35a f3b92d73c7' +
    '0d8f218 fc03db4673dfdc8a2 f411da3079f957568 fc12a9da03f98db63 f403' +
    'af6fe74c25f74 fbeab4c6b01f30ec0 f41077119ac5981c8 fc01e207e26946bf' +
    '0 f3f9e48c456433160 faa37b4bbecd60f84 fc0391189c9ebf933 f24a1f58ed' +
    '7f3fbc4 fc129e0be2687f87c|f40c0414f01897456',
    'sumprod|fbedda1102446e741 f3e023a88f8d5c6f2 fbed18dcb79fe7ba1 f3b1' +
    'b89b439e2f8ba f3fb55376989ddfd4 fbadb59c59044c26b fbb2063011baaa4f' +
    '0 f39b2d0b62e5d0914 f3af1b66e6090fd0e fbe64293a98f23aa6 fba7718887' +
    '1cc8b07 f39b720c58cddaf18 f3f7e0a099a5df41c f3f7675d12f2f9b7b fbd0' +
    '06e85109e14ee fbcb73b950a83b9f2 fbf841ba9f7bd7de5/fbf841ba9f7bd7de' +
    '5 fbcb73b950a83b9f2 fbd006e85109e14ee f3f7675d12f2f9b7b f3f7e0a099' +
    'a5df41c f39b720c58cddaf18 fba77188871cc8b07 fbe64293a98f23aa6 f3af' +
    '1b66e6090fd0e f39b2d0b62e5d0914 fbb2063011baaa4f0 fbadb59c59044c26' +
    'b f3fb55376989ddfd4 f3b1b89b439e2f8ba fbed18dcb79fe7ba1 f3e023a88f' +
    '8d5c6f2 fbedda1102446e741|f3f5405849cb8386e',
    'sumprod|fbedda1102446e741 f3e023a88f8d5c6f2 fbed18dcb79fe7ba1 f3b1' +
    'b89b439e2f8ba f3fb55376989ddfd4 fbadb59c59044c26b fbb2063011baaa4f' +
    '0 f39b2d0b62e5d0914 f3af1b66e6090fd0e fbe64293a98f23aa6 fba7718887' +
    '1cc8b07 f39b720c58cddaf18 f3f7e0a099a5df41c f3f7675d12f2f9b7b fbd0' +
    '06e85109e14ee fbcb73b950a83b9f2 fbf841ba9f7bd7de5/f3edda1102446e74' +
    '1 fbe023a88f8d5c6f2 f3ed18dcb79fe7ba1 fbb1b89b439e2f8ba fbfb553769' +
    '89ddfd4 f3adb59c59044c26b f3b2063011baaa4f0 fb9b2d0b62e5d0914 fbaf' +
    '1b66e6090fd0e f3e64293a98f23aa6 f3a77188871cc8b07 fb9b720c58cddaf1' +
    '8 fbf7e0a099a5df41c fbf7675d12f2f9b7b f3d006e85109e14ee f3cb73b950' +
    'a83b9f2 f3f841ba9f7bd7de5|fbf7d29cd273dc7cb',
    'hypots|f3f7b5a636c57dac5 f3b205d4c781a5fb3 f39d187df959269d0 f3cdf' +
    '0b37319b93e2 f3e6bff4702c710cb fbe5747bf8d9df365 f3e22041b567a1b55' +
    ' f3b82bc20084980f9 f3dc5ccaf89ceaecf fb9a820e2bd4d09d7 f3b18b21d86' +
    '9f4197 fba0071ab9989c78c f3c01f50666a96e5f fbd536a5dc7dcf4e5 f3c29' +
    '490021ad4326 fbca5225800bf989b f3a87169f361e7092|f3f7b5a636c5c0fc5',
    'fsum|f3f7b5a636c57dac5 f3b205d4c781a5fb3 f39d187df959269d0 f3cdf0b' +
    '37319b93e2 f3e6bff4702c710cb fbe5747bf8d9df365 f3e22041b567a1b55 f' +
    '3b82bc20084980f9 f3dc5ccaf89ceaecf fb9a820e2bd4d09d7 f3b18b21d869f' +
    '4197 fba0071ab9989c78c f3c01f50666a96e5f fbd536a5dc7dcf4e5 f3c2949' +
    '0021ad4326 fbca5225800bf989b f3a87169f361e7092|f3f7b5a6c2ce115e9',
    'prod|f3f7b5a636c57dac5 f3b205d4c781a5fb3 f39d187df959269d0 f3cdf0b' +
    '37319b93e2 f3e6bff4702c710cb fbe5747bf8d9df365 f3e22041b567a1b55 f' +
    '3b82bc20084980f9 f3dc5ccaf89ceaecf fb9a820e2bd4d09d7 f3b18b21d869f' +
    '4197 fba0071ab9989c78c f3c01f50666a96e5f fbd536a5dc7dcf4e5 f3c2949' +
    '0021ad4326 fbca5225800bf989b f3a87169f361e7092|f81f4dac94a36acf6',
    'dist|f3f7b5a636c57dac5 f3b205d4c781a5fb3 f39d187df959269d0 f3cdf0b' +
    '37319b93e2 f3e6bff4702c710cb fbe5747bf8d9df365 f3e22041b567a1b55 f' +
    '3b82bc20084980f9 f3dc5ccaf89ceaecf fb9a820e2bd4d09d7 f3b18b21d869f' +
    '4197 fba0071ab9989c78c f3c01f50666a96e5f fbd536a5dc7dcf4e5 f3c2949' +
    '0021ad4326 fbca5225800bf989b f3a87169f361e7092/f1f8929926998874b f' +
    '404154a778d7dad0 f403fee045fe629b4 f4120dc33f2fada28 f40f8f21327c0' +
    '68b0 fc0332324d25be19a fc01d7a4cd9d316a0 fbbc25c23253ecb67 fc02edc' +
    '6e3198dda8 fc03df11caad506ce fbdc2d3158fc0d64f fc03491e1203767d4 f' +
    '40cf25be2e57c2c0 fba0832ef66ef2c38 fc0356202e4574bc0 f4028118c51f7' +
    '4a1c f400f84b9f1356d00|f4121272ac7bfa7c1',
    'dist|f3f7b5a636c57dac5 f3b205d4c781a5fb3 f39d187df959269d0 f3cdf0b' +
    '37319b93e2 f3e6bff4702c710cb fbe5747bf8d9df365 f3e22041b567a1b55 f' +
    '3b82bc20084980f9 f3dc5ccaf89ceaecf fb9a820e2bd4d09d7 f3b18b21d869f' +
    '4197 fba0071ab9989c78c f3c01f50666a96e5f fbd536a5dc7dcf4e5 f3c2949' +
    '0021ad4326 fbca5225800bf989b f3a87169f361e7092/f3b205d4c781a5fb3 f' +
    '39d187df959269d0 f3cdf0b37319b93e2 f3e6bff4702c710cb fbe5747bf8d9d' +
    'f365 f3e22041b567a1b55 f3b82bc20084980f9 f3dc5ccaf89ceaecf fb9a820' +
    'e2bd4d09d7 f3b18b21d869f4197 fba0071ab9989c78c f3c01f50666a96e5f f' +
    'bd536a5dc7dcf4e5 f3c29490021ad4326 fbca5225800bf989b f3a87169f361e' +
    '7092 f3f7b5a636c57dac5|f3f83576fb185f55d',
    'sumprod|f3f7b5a636c57dac5 f3b205d4c781a5fb3 f39d187df959269d0 f3cd' +
    'f0b37319b93e2 f3e6bff4702c710cb fbe5747bf8d9df365 f3e22041b567a1b5' +
    '5 f3b82bc20084980f9 f3dc5ccaf89ceaecf fb9a820e2bd4d09d7 f3b18b21d8' +
    '69f4197 fba0071ab9989c78c f3c01f50666a96e5f fbd536a5dc7dcf4e5 f3c2' +
    '9490021ad4326 fbca5225800bf989b f3a87169f361e7092/f1f8929926998874' +
    'b f404154a778d7dad0 f403fee045fe629b4 f4120dc33f2fada28 f40f8f2132' +
    '7c068b0 fc0332324d25be19a fc01d7a4cd9d316a0 fbbc25c23253ecb67 fc02' +
    'edc6e3198dda8 fc03df11caad506ce fbdc2d3158fc0d64f fc03491e1203767d' +
    '4 f40cf25be2e57c2c0 fba0832ef66ef2c38 fc0356202e4574bc0 f4028118c5' +
    '1f74a1c f400f84b9f1356d00|f3f75d3abe007caf9',
    'sumprod|f3f7b5a636c57dac5 f3b205d4c781a5fb3 f39d187df959269d0 f3cd' +
    'f0b37319b93e2 f3e6bff4702c710cb fbe5747bf8d9df365 f3e22041b567a1b5' +
    '5 f3b82bc20084980f9 f3dc5ccaf89ceaecf fb9a820e2bd4d09d7 f3b18b21d8' +
    '69f4197 fba0071ab9989c78c f3c01f50666a96e5f fbd536a5dc7dcf4e5 f3c2' +
    '9490021ad4326 fbca5225800bf989b f3a87169f361e7092/f3a87169f361e709' +
    '2 fbca5225800bf989b f3c29490021ad4326 fbd536a5dc7dcf4e5 f3c01f5066' +
    '6a96e5f fba0071ab9989c78c f3b18b21d869f4197 fb9a820e2bd4d09d7 f3dc' +
    '5ccaf89ceaecf f3b82bc20084980f9 f3e22041b567a1b55 fbe5747bf8d9df36' +
    '5 f3e6bff4702c710cb f3cdf0b37319b93e2 f39d187df959269d0 f3b205d4c7' +
    '81a5fb3 f3f7b5a636c57dac5|f3b9db395fd991134',
    'sumprod|f3f7b5a636c57dac5 f3b205d4c781a5fb3 f39d187df959269d0 f3cd' +
    'f0b37319b93e2 f3e6bff4702c710cb fbe5747bf8d9df365 f3e22041b567a1b5' +
    '5 f3b82bc20084980f9 f3dc5ccaf89ceaecf fb9a820e2bd4d09d7 f3b18b21d8' +
    '69f4197 fba0071ab9989c78c f3c01f50666a96e5f fbd536a5dc7dcf4e5 f3c2' +
    '9490021ad4326 fbca5225800bf989b f3a87169f361e7092/fbf7b5a636c57dac' +
    '5 fbb205d4c781a5fb3 fb9d187df959269d0 fbcdf0b37319b93e2 fbe6bff470' +
    '2c710cb f3e5747bf8d9df365 fbe22041b567a1b55 fbb82bc20084980f9 fbdc' +
    '5ccaf89ceaecf f39a820e2bd4d09d7 fbb18b21d869f4197 f3a0071ab9989c78' +
    'c fbc01f50666a96e5f f3d536a5dc7dcf4e5 fbc29490021ad4326 f3ca522580' +
    '0bf989b fba87169f361e7092|fbf0761871751c85e',
    'hypots|fbe773132b23fe479 fbc2f4cd69f680f6e f3a30e78b11e1f349 fbb1c' +
    'ec73951c2e91 f3f108a4177c0a27a fbbc0c77c8cb52cc4 fbaf270a2e89e34b3' +
    ' f3ddb7962a09cd1fb f3dc33cb86ae73b18 fbc476e16527fc035 fbc7fa672a0' +
    'df3453 fbe69d62f3112431d fbc0f15e07f0c18b1 fbf0dfdae0a4038cc f3e76' +
    '249705d0b344 fbda2e44c2cb22b90 f3ecf9d9a8f8809d0|f3f1658fbefaed43d',
    'fsum|fbe773132b23fe479 fbc2f4cd69f680f6e f3a30e78b11e1f349 fbb1cec' +
    '73951c2e91 f3f108a4177c0a27a fbbc0c77c8cb52cc4 fbaf270a2e89e34b3 f' +
    '3ddb7962a09cd1fb f3dc33cb86ae73b18 fbc476e16527fc035 fbc7fa672a0df' +
    '3453 fbe69d62f3112431d fbc0f15e07f0c18b1 fbf0dfdae0a4038cc f3e7624' +
    '9705d0b344 fbda2e44c2cb22b90 f3ecf9d9a8f8809d0|f3ee426dc2ff6a30e',
    'prod|fbe773132b23fe479 fbc2f4cd69f680f6e f3a30e78b11e1f349 fbb1cec' +
    '73951c2e91 f3f108a4177c0a27a fbbc0c77c8cb52cc4 fbaf270a2e89e34b3 f' +
    '3ddb7962a09cd1fb f3dc33cb86ae73b18 fbc476e16527fc035 fbc7fa672a0df' +
    '3453 fbe69d62f3112431d fbc0f15e07f0c18b1 fbf0dfdae0a4038cc f3e7624' +
    '9705d0b344 fbda2e44c2cb22b90 f3ecf9d9a8f8809d0|f8f98031e5dbf8cc3',
    'dist|fbe773132b23fe479 fbc2f4cd69f680f6e f3a30e78b11e1f349 fbb1cec' +
    '73951c2e91 f3f108a4177c0a27a fbbc0c77c8cb52cc4 fbaf270a2e89e34b3 f' +
    '3ddb7962a09cd1fb f3dc33cb86ae73b18 fbc476e16527fc035 fbc7fa672a0df' +
    '3453 fbe69d62f3112431d fbc0f15e07f0c18b1 fbf0dfdae0a4038cc f3e7624' +
    '9705d0b344 fbda2e44c2cb22b90 f3ecf9d9a8f8809d0/f4023befdcdd89414 f' +
    '08282dd31fef3c44 f3e77cb91f3149934 f399f5d6ea405e2b0 fbabaff3a95cf' +
    'ae05 f40f41e83529a1350 fc124badd0eddb0d2 fc03161a52f0b98c6 f8e8fb8' +
    'cdc487f8ba f41207acecf6b560c faf63bf480fc5cff3 f7530c5575f33943c f' +
    '4029bf862a258abc fc02f6a217f96d1f4 fc037d2d40188d5ff fa7642fd9f15b' +
    '405a fc01af8dc0af28238|f7530c5575f33943c',
    'dist|fbe773132b23fe479 fbc2f4cd69f680f6e f3a30e78b11e1f349 fbb1cec' +
    '73951c2e91 f3f108a4177c0a27a fbbc0c77c8cb52cc4 fbaf270a2e89e34b3 f' +
    '3ddb7962a09cd1fb f3dc33cb86ae73b18 fbc476e16527fc035 fbc7fa672a0df' +
    '3453 fbe69d62f3112431d fbc0f15e07f0c18b1 fbf0dfdae0a4038cc f3e7624' +
    '9705d0b344 fbda2e44c2cb22b90 f3ecf9d9a8f8809d0/fbc2f4cd69f680f6e f' +
    '3a30e78b11e1f349 fbb1cec73951c2e91 f3f108a4177c0a27a fbbc0c77c8cb5' +
    '2cc4 fbaf270a2e89e34b3 f3ddb7962a09cd1fb f3dc33cb86ae73b18 fbc476e' +
    '16527fc035 fbc7fa672a0df3453 fbe69d62f3112431d fbc0f15e07f0c18b1 f' +
    'bf0dfdae0a4038cc f3e76249705d0b344 fbda2e44c2cb22b90 f3ecf9d9a8f88' +
    '09d0 fbe773132b23fe479|f3f1f9d802dcbefc5',
    'sumprod|fbe773132b23fe479 fbc2f4cd69f680f6e f3a30e78b11e1f349 fbb1' +
    'cec73951c2e91 f3f108a4177c0a27a fbbc0c77c8cb52cc4 fbaf270a2e89e34b' +
    '3 f3ddb7962a09cd1fb f3dc33cb86ae73b18 fbc476e16527fc035 fbc7fa672a' +
    '0df3453 fbe69d62f3112431d fbc0f15e07f0c18b1 fbf0dfdae0a4038cc f3e7' +
    '6249705d0b344 fbda2e44c2cb22b90 f3ecf9d9a8f8809d0/f4023befdcdd8941' +
    '4 f08282dd31fef3c44 f3e77cb91f3149934 f399f5d6ea405e2b0 fbabaff3a9' +
    '5cfae05 f40f41e83529a1350 fc124badd0eddb0d2 fc03161a52f0b98c6 f8e8' +
    'fb8cdc487f8ba f41207acecf6b560c faf63bf480fc5cff3 f7530c5575f33943' +
    'c f4029bf862a258abc fc02f6a217f96d1f4 fc037d2d40188d5ff fa7642fd9f' +
    '15b405a fc01af8dc0af28238|ff3ab14d96c7a1113',
    'sumprod|fbe773132b23fe479 fbc2f4cd69f680f6e f3a30e78b11e1f349 fbb1' +
    'cec73951c2e91 f3f108a4177c0a27a fbbc0c77c8cb52cc4 fbaf270a2e89e34b' +
    '3 f3ddb7962a09cd1fb f3dc33cb86ae73b18 fbc476e16527fc035 fbc7fa672a' +
    '0df3453 fbe69d62f3112431d fbc0f15e07f0c18b1 fbf0dfdae0a4038cc f3e7' +
    '6249705d0b344 fbda2e44c2cb22b90 f3ecf9d9a8f8809d0/f3ecf9d9a8f8809d' +
    '0 fbda2e44c2cb22b90 f3e76249705d0b344 fbf0dfdae0a4038cc fbc0f15e07' +
    'f0c18b1 fbe69d62f3112431d fbc7fa672a0df3453 fbc476e16527fc035 f3dc' +
    '33cb86ae73b18 f3ddb7962a09cd1fb fbaf270a2e89e34b3 fbbc0c77c8cb52cc' +
    '4 f3f108a4177c0a27a fbb1cec73951c2e91 f3a30e78b11e1f349 fbc2f4cd69' +
    'f680f6e fbe773132b23fe479|fbd66e9e2817dd6c6',
    'sumprod|fbe773132b23fe479 fbc2f4cd69f680f6e f3a30e78b11e1f349 fbb1' +
    'cec73951c2e91 f3f108a4177c0a27a fbbc0c77c8cb52cc4 fbaf270a2e89e34b' +
    '3 f3ddb7962a09cd1fb f3dc33cb86ae73b18 fbc476e16527fc035 fbc7fa672a' +
    '0df3453 fbe69d62f3112431d fbc0f15e07f0c18b1 fbf0dfdae0a4038cc f3e7' +
    '6249705d0b344 fbda2e44c2cb22b90 f3ecf9d9a8f8809d0/f3e773132b23fe47' +
    '9 f3c2f4cd69f680f6e fba30e78b11e1f349 f3b1cec73951c2e91 fbf108a417' +
    '7c0a27a f3bc0c77c8cb52cc4 f3af270a2e89e34b3 fbddb7962a09cd1fb fbdc' +
    '33cb86ae73b18 f3c476e16527fc035 f3c7fa672a0df3453 f3e69d62f3112431' +
    'd f3c0f15e07f0c18b1 f3f0dfdae0a4038cc fbe76249705d0b344 f3da2e44c2' +
    'cb22b90 fbecf9d9a8f8809d0|fbe3f36a3b5ec48da',
    'hypots|f412d28657aa39d3e f410dd1a79dfc1918 f4115f17c38579dbc fc121' +
    '626c1e08522c fc11cb426c2f44378 f4125f91508afa46e f41254649cb85622a' +
    ' f41146cf745c00108 f412b2c6a67d3e3c0 fc102cf9a76b4b1f8 f4119009a6c' +
    '0bf92c fc1244c994f865722 fc12d3c173860bbca fc106159aa0203db8 fc12b' +
    '1b1e9e9ea60c f40fa6cc8adae12f0 f412e1a43201d0648|f41440feae493596b',
    'fsum|f412d28657aa39d3e f410dd1a79dfc1918 f4115f17c38579dbc fc12162' +
    '6c1e08522c fc11cb426c2f44378 f4125f91508afa46e f41254649cb85622a f' +
    '41146cf745c00108 f412b2c6a67d3e3c0 fc102cf9a76b4b1f8 f4119009a6c0b' +
    'f92c fc1244c994f865722 fc12d3c173860bbca fc106159aa0203db8 fc12b1b' +
    '1e9e9ea60c f40fa6cc8adae12f0 f412e1a43201d0648|f413bc32feea95cd7',
    'prod|f412d28657aa39d3e f410dd1a79dfc1918 f4115f17c38579dbc fc12162' +
    '6c1e08522c fc11cb426c2f44378 f4125f91508afa46e f41254649cb85622a f' +
    '41146cf745c00108 f412b2c6a67d3e3c0 fc102cf9a76b4b1f8 f4119009a6c0b' +
    'f92c fc1244c994f865722 fc12d3c173860bbca fc106159aa0203db8 fc12b1b' +
    '1e9e9ea60c f40fa6cc8adae12f0 f412e1a43201d0648|fd3f1612793a28197',
    'dist|f412d28657aa39d3e f410dd1a79dfc1918 f4115f17c38579dbc fc12162' +
    '6c1e08522c fc11cb426c2f44378 f4125f91508afa46e f41254649cb85622a f' +
    '41146cf745c00108 f412b2c6a67d3e3c0 fc102cf9a76b4b1f8 f4119009a6c0b' +
    'f92c fc1244c994f865722 fc12d3c173860bbca fc106159aa0203db8 fc12b1b' +
    '1e9e9ea60c f40fa6cc8adae12f0 f412e1a43201d0648/fddc8e3c34c2b38b7 f' +
    'bc9bebc10422c141 f9d1277503d296f00 f3da54bde28041762 f403e877b6655' +
    '6094 fc0421da57574c27a f6293d01d286cedcb f1cd1f6246095ec9a fc02cc6' +
    '1cb1012d5c fb2a0020d3f21e284 f41216bfa4a7eb5dc f4127fa97c3db84ba f' +
    'c108f7db177a793c f3f8072204ab2af60 fc03af842b5919c96 f3e6672f95331' +
    '2422 fc12bfb0f58cd32aa|f6293d01d286cedcb',
    'dist|f412d28657aa39d3e f410dd1a79dfc1918 f4115f17c38579dbc fc12162' +
    '6c1e08522c fc11cb426c2f44378 f4125f91508afa46e f41254649cb85622a f' +
    '41146cf745c00108 f412b2c6a67d3e3c0 fc102cf9a76b4b1f8 f4119009a6c0b' +
    'f92c fc1244c994f865722 fc12d3c173860bbca fc106159aa0203db8 fc12b1b' +
    '1e9e9ea60c f40fa6cc8adae12f0 f412e1a43201d0648/f410dd1a79dfc1918 f' +
    '4115f17c38579dbc fc121626c1e08522c fc11cb426c2f44378 f4125f91508af' +
    'a46e f41254649cb85622a f41146cf745c00108 f412b2c6a67d3e3c0 fc102cf' +
    '9a76b4b1f8 f4119009a6c0bf92c fc1244c994f865722 fc12d3c173860bbca f' +
    'c106159aa0203db8 fc12b1b1e9e9ea60c f40fa6cc8adae12f0 f412e1a43201d' +
    '0648 f412d28657aa39d3e|f4146979896b904b3',
    'sumprod|f412d28657aa39d3e f410dd1a79dfc1918 f4115f17c38579dbc fc12' +
    '1626c1e08522c fc11cb426c2f44378 f4125f91508afa46e f41254649cb85622' +
    'a f41146cf745c00108 f412b2c6a67d3e3c0 fc102cf9a76b4b1f8 f4119009a6' +
    'c0bf92c fc1244c994f865722 fc12d3c173860bbca fc106159aa0203db8 fc12' +
    'b1b1e9e9ea60c f40fa6cc8adae12f0 f412e1a43201d0648/fddc8e3c34c2b38b' +
    '7 fbc9bebc10422c141 f9d1277503d296f00 f3da54bde28041762 f403e877b6' +
    '6556094 fc0421da57574c27a f6293d01d286cedcb f1cd1f6246095ec9a fc02' +
    'cc61cb1012d5c fb2a0020d3f21e284 f41216bfa4a7eb5dc f4127fa97c3db84b' +
    'a fc108f7db177a793c f3f8072204ab2af60 fc03af842b5919c96 f3e6672f95' +
    '3312422 fc12bfb0f58cd32aa|f63ca5830262a7a8e',
    'sumprod|f412d28657aa39d3e f410dd1a79dfc1918 f4115f17c38579dbc fc12' +
    '1626c1e08522c fc11cb426c2f44378 f4125f91508afa46e f41254649cb85622' +
    'a f41146cf745c00108 f412b2c6a67d3e3c0 fc102cf9a76b4b1f8 f4119009a6' +
    'c0bf92c fc1244c994f865722 fc12d3c173860bbca fc106159aa0203db8 fc12' +
    'b1b1e9e9ea60c f40fa6cc8adae12f0 f412e1a43201d0648/f412e1a43201d064' +
    '8 f40fa6cc8adae12f0 fc12b1b1e9e9ea60c fc106159aa0203db8 fc12d3c173' +
    '860bbca fc1244c994f865722 f4119009a6c0bf92c fc102cf9a76b4b1f8 f412' +
    'b2c6a67d3e3c0 f41146cf745c00108 f41254649cb85622a f4125f91508afa46' +
    'e fc11cb426c2f44378 fc121626c1e08522c f4115f17c38579dbc f410dd1a79' +
    'dfc1918 f412d28657aa39d3e|f4283b666cdebb1d0',
    'sumprod|f412d28657aa39d3e f410dd1a79dfc1918 f4115f17c38579dbc fc12' +
    '1626c1e08522c fc11cb426c2f44378 f4125f91508afa46e f41254649cb85622' +
    'a f41146cf745c00108 f412b2c6a67d3e3c0 fc102cf9a76b4b1f8 f4119009a6' +
    'c0bf92c fc1244c994f865722 fc12d3c173860bbca fc106159aa0203db8 fc12' +
    'b1b1e9e9ea60c f40fa6cc8adae12f0 f412e1a43201d0648/fc12d28657aa39d3' +
    'e fc10dd1a79dfc1918 fc115f17c38579dbc f4121626c1e08522c f411cb426c' +
    '2f44378 fc125f91508afa46e fc1254649cb85622a fc1146cf745c00108 fc12' +
    'b2c6a67d3e3c0 f4102cf9a76b4b1f8 fc119009a6c0bf92c f41244c994f86572' +
    '2 f412d3c173860bbca f4106159aa0203db8 f412b1b1e9e9ea60c fc0fa6cc8a' +
    'dae12f0 fc12e1a43201d0648|fc29927db11555e6a',
    'hypots|f40a5dc3138376f00 fc11bfd17f80cd846 fc0e04219c5d50d10 fc12b' +
    '8d7032ec1e18 f41023178054b3660 f40f5b23ea58746f0 f4125e6a3995b9564' +
    ' fc11545ea4e33c51e fc12e5d25fad5f033 fc0a4f233fc6b9900 f412b79659e' +
    'e195be fc0fa410d3ba9f8f0 fc11e09e6daa24771 f41142be182433f34 f412d' +
    'a95288956534 f411d381bc7d5754c fc0e7bef08df9f4d0|f41411d9ff936e864',
    'fsum|f40a5dc3138376f00 fc11bfd17f80cd846 fc0e04219c5d50d10 fc12b8d' +
    '7032ec1e18 f41023178054b3660 f40f5b23ea58746f0 f4125e6a3995b9564 f' +
    'c11545ea4e33c51e fc12e5d25fad5f033 fc0a4f233fc6b9900 f412b79659ee1' +
    '95be fc0fa410d3ba9f8f0 fc11e09e6daa24771 f41142be182433f34 f412da9' +
    '5288956534 f411d381bc7d5754c fc0e7bef08df9f4d0|f410e96b4b8e2f3c2',
    'prod|f40a5dc3138376f00 fc11bfd17f80cd846 fc0e04219c5d50d10 fc12b8d' +
    '7032ec1e18 f41023178054b3660 f40f5b23ea58746f0 f4125e6a3995b9564 f' +
    'c11545ea4e33c51e fc12e5d25fad5f033 fc0a4f233fc6b9900 f412b79659ee1' +
    '95be fc0fa410d3ba9f8f0 fc11e09e6daa24771 f41142be182433f34 f412da9' +
    '5288956534 f411d381bc7d5754c fc0e7bef08df9f4d0|fd26e877532719881',
    'dist|f40a5dc3138376f00 fc11bfd17f80cd846 fc0e04219c5d50d10 fc12b8d' +
    '7032ec1e18 f41023178054b3660 f40f5b23ea58746f0 f4125e6a3995b9564 f' +
    'c11545ea4e33c51e fc12e5d25fad5f033 fc0a4f233fc6b9900 f412b79659ee1' +
    '95be fc0fa410d3ba9f8f0 fc11e09e6daa24771 f41142be182433f34 f412da9' +
    '5288956534 f411d381bc7d5754c fc0e7bef08df9f4d0/fc650170b6a70ddfe f' +
    '3bfba657bd1ba9de f403f90230b6c6ad8 fc026ddeb550eaa26 f16e1b54697d4' +
    '5900 f4023e03598219d90 fc03f8173607d5ccf fc042a350271e6e59 fd07658' +
    'c9fd6ccb2e fc10bc04bc83b0bec fc0203c93571c0268 f40018a82b28683a0 f' +
    'ceee4be6b0b20960 f3ed221faee4bc21f fc025a9cfa549bd06 faf4486b9829a' +
    'b4fd f401c277d5eecc558|f507658c9fd6ccb33',
    'dist|f40a5dc3138376f00 fc11bfd17f80cd846 fc0e04219c5d50d10 fc12b8d' +
    '7032ec1e18 f41023178054b3660 f40f5b23ea58746f0 f4125e6a3995b9564 f' +
    'c11545ea4e33c51e fc12e5d25fad5f033 fc0a4f233fc6b9900 f412b79659ee1' +
    '95be fc0fa410d3ba9f8f0 fc11e09e6daa24771 f41142be182433f34 f412da9' +
    '5288956534 f411d381bc7d5754c fc0e7bef08df9f4d0/fc11bfd17f80cd846 f' +
    'c0e04219c5d50d10 fc12b8d7032ec1e18 f41023178054b3660 f40f5b23ea587' +
    '46f0 f4125e6a3995b9564 fc11545ea4e33c51e fc12e5d25fad5f033 fc0a4f2' +
    '33fc6b9900 f412b79659ee195be fc0fa410d3ba9f8f0 fc11e09e6daa24771 f' +
    '41142be182433f34 f412da95288956534 f411d381bc7d5754c fc0e7bef08df9' +
    'f4d0 f40a5dc3138376f00|f41469d2f2df7456e',
    'sumprod|f40a5dc3138376f00 fc11bfd17f80cd846 fc0e04219c5d50d10 fc12' +
    'b8d7032ec1e18 f41023178054b3660 f40f5b23ea58746f0 f4125e6a3995b956' +
    '4 fc11545ea4e33c51e fc12e5d25fad5f033 fc0a4f233fc6b9900 f412b79659' +
    'ee195be fc0fa410d3ba9f8f0 fc11e09e6daa24771 f41142be182433f34 f412' +
    'da95288956534 f411d381bc7d5754c fc0e7bef08df9f4d0/fc650170b6a70ddf' +
    'e f3bfba657bd1ba9de f403f90230b6c6ad8 fc026ddeb550eaa26 f16e1b5469' +
    '7d45900 f4023e03598219d90 fc03f8173607d5ccf fc042a350271e6e59 fd07' +
    '658c9fd6ccb2e fc10bc04bc83b0bec fc0203c93571c0268 f40018a82b28683a' +
    '0 fceee4be6b0b20960 f3ed221faee4bc21f fc025a9cfa549bd06 faf4486b98' +
    '29ab4fd f401c277d5eecc558|f51b53449f58f4285',
    'sumprod|f40a5dc3138376f00 fc11bfd17f80cd846 fc0e04219c5d50d10 fc12' +
    'b8d7032ec1e18 f41023178054b3660 f40f5b23ea58746f0 f4125e6a3995b956' +
    '4 fc11545ea4e33c51e fc12e5d25fad5f033 fc0a4f233fc6b9900 f412b79659' +
    'ee195be fc0fa410d3ba9f8f0 fc11e09e6daa24771 f41142be182433f34 f412' +
    'da95288956534 f411d381bc7d5754c fc0e7bef08df9f4d0/fc0e7bef08df9f4d' +
    '0 f411d381bc7d5754c f412da95288956534 f41142be182433f34 fc11e09e6d' +
    'aa24771 fc0fa410d3ba9f8f0 f412b79659ee195be fc0a4f233fc6b9900 fc12' +
    'e5d25fad5f033 fc11545ea4e33c51e f4125e6a3995b9564 f40f5b23ea58746f' +
    '0 f41023178054b3660 fc12b8d7032ec1e18 fc0e04219c5d50d10 fc11bfd17f' +
    '80cd846 f40a5dc3138376f00|f426d9beee3d85df6',
    'sumprod|f40a5dc3138376f00 fc11bfd17f80cd846 fc0e04219c5d50d10 fc12' +
    'b8d7032ec1e18 f41023178054b3660 f40f5b23ea58746f0 f4125e6a3995b956' +
    '4 fc11545ea4e33c51e fc12e5d25fad5f033 fc0a4f233fc6b9900 f412b79659' +
    'ee195be fc0fa410d3ba9f8f0 fc11e09e6daa24771 f41142be182433f34 f412' +
    'da95288956534 f411d381bc7d5754c fc0e7bef08df9f4d0/fc0a5dc3138376f0' +
    '0 f411bfd17f80cd846 f40e04219c5d50d10 f412b8d7032ec1e18 fc10231780' +
    '54b3660 fc0f5b23ea58746f0 fc125e6a3995b9564 f411545ea4e33c51e f412' +
    'e5d25fad5f033 f40a4f233fc6b9900 fc12b79659ee195be f40fa410d3ba9f8f' +
    '0 f411e09e6daa24771 fc1142be182433f34 fc12da95288956534 fc11d381bc' +
    '7d5754c f40e7bef08df9f4d0|fc2924f2acbbb8d2b',
    'hypots|fc12b80872b7006c9 fc127316d7138ec67 fc12b2bae4ca17df2 f4117' +
    '6a81b266250c fc1143e553114b5a8 f4115e6ffe9561e58 f411a31229e4f8ab8' +
    ' fc124d285d46df1f6 fc12d4fdec1ed109c f411fa6c562fa0bbc f40f9e728d4' +
    'f7f940 f410aa0c206e00e00 fc1237b6011d9fbfc f4126e34ad56c7fbe fc129' +
    'c49b6b59228f f4114ce81d146144c fc125eeb7cbaea826|f4143df281145a12f',
    'fsum|fc12b80872b7006c9 fc127316d7138ec67 fc12b2bae4ca17df2 f41176a' +
    '81b266250c fc1143e553114b5a8 f4115e6ffe9561e58 f411a31229e4f8ab8 f' +
    'c124d285d46df1f6 fc12d4fdec1ed109c f411fa6c562fa0bbc f40f9e728d4f7' +
    'f940 f410aa0c206e00e00 fc1237b6011d9fbfc f4126e34ad56c7fbe fc129c4' +
    '9b6b59228f f4114ce81d146144c fc125eeb7cbaea826|fc14ba263ce0a06f0',
    'prod|fc12b80872b7006c9 fc127316d7138ec67 fc12b2bae4ca17df2 f41176a' +
    '81b266250c fc1143e553114b5a8 f4115e6ffe9561e58 f411a31229e4f8ab8 f' +
    'c124d285d46df1f6 fc12d4fdec1ed109c f411fa6c562fa0bbc f40f9e728d4f7' +
    'f940 f410aa0c206e00e00 fc1237b6011d9fbfc f4126e34ad56c7fbe fc129c4' +
    '9b6b59228f f4114ce81d146144c fc125eeb7cbaea826|fd4116e5db9860e5b',
    'dist|fc12b80872b7006c9 fc127316d7138ec67 fc12b2bae4ca17df2 f41176a' +
    '81b266250c fc1143e553114b5a8 f4115e6ffe9561e58 f411a31229e4f8ab8 f' +
    'c124d285d46df1f6 fc12d4fdec1ed109c f411fa6c562fa0bbc f40f9e728d4f7' +
    'f940 f410aa0c206e00e00 fc1237b6011d9fbfc f4126e34ad56c7fbe fc129c4' +
    '9b6b59228f f4114ce81d146144c fc125eeb7cbaea826/f17ce3b4952a1fd82 f' +
    'c1219420353fc49a fc027c2ac81d7ddce f4034a6a913887352 f412aa825da12' +
    '86a8 f403d5d570091d25c f2b4167bf22d80a3b fc011b938ff7fc740 f4123d8' +
    'dfb3632c54 f412178e267b380a0 fa2f44252a0aa5a4e f404385194482b744 f' +
    '40426ff9860153ce f404029b7252e5144 f411c029b5be8fc08 f4023adb0f0b7' +
    '47a0 fc1225da98aac8c28|f41477af320c88863',
    'dist|fc12b80872b7006c9 fc127316d7138ec67 fc12b2bae4ca17df2 f41176a' +
    '81b266250c fc1143e553114b5a8 f4115e6ffe9561e58 f411a31229e4f8ab8 f' +
    'c124d285d46df1f6 fc12d4fdec1ed109c f411fa6c562fa0bbc f40f9e728d4f7' +
    'f940 f410aa0c206e00e00 fc1237b6011d9fbfc f4126e34ad56c7fbe fc129c4' +
    '9b6b59228f f4114ce81d146144c fc125eeb7cbaea826/fc127316d7138ec67 f' +
    'c12b2bae4ca17df2 f41176a81b266250c fc1143e553114b5a8 f4115e6ffe956' +
    '1e58 f411a31229e4f8ab8 fc124d285d46df1f6 fc12d4fdec1ed109c f411fa6' +
    'c562fa0bbc f40f9e728d4f7f940 f410aa0c206e00e00 fc1237b6011d9fbfc f' +
    '4126e34ad56c7fbe fc129c49b6b59228f f4114ce81d146144c fc125eeb7cbae' +
    'a826 fc12b80872b7006c9|f414ca61767d1dd0f',
    'sumprod|fc12b80872b7006c9 fc127316d7138ec67 fc12b2bae4ca17df2 f411' +
    '76a81b266250c fc1143e553114b5a8 f4115e6ffe9561e58 f411a31229e4f8ab' +
    '8 fc124d285d46df1f6 fc12d4fdec1ed109c f411fa6c562fa0bbc f40f9e728d' +
    '4f7f940 f410aa0c206e00e00 fc1237b6011d9fbfc f4126e34ad56c7fbe fc12' +
    '9c49b6b59228f f4114ce81d146144c fc125eeb7cbaea826/f17ce3b4952a1fd8' +
    '2 fc1219420353fc49a fc027c2ac81d7ddce f4034a6a913887352 f412aa825d' +
    'a1286a8 f403d5d570091d25c f2b4167bf22d80a3b fc011b938ff7fc740 f412' +
    '3d8dfb3632c54 f412178e267b380a0 fa2f44252a0aa5a4e f404385194482b74' +
    '4 f40426ff9860153ce f404029b7252e5144 f411c029b5be8fc08 f4023adb0f' +
    '0b747a0 fc1225da98aac8c28|fc23f592c1c6bc153',
    'sumprod|fc12b80872b7006c9 fc127316d7138ec67 fc12b2bae4ca17df2 f411' +
    '76a81b266250c fc1143e553114b5a8 f4115e6ffe9561e58 f411a31229e4f8ab' +
    '8 fc124d285d46df1f6 fc12d4fdec1ed109c f411fa6c562fa0bbc f40f9e728d' +
    '4f7f940 f410aa0c206e00e00 fc1237b6011d9fbfc f4126e34ad56c7fbe fc12' +
    '9c49b6b59228f f4114ce81d146144c fc125eeb7cbaea826/fc125eeb7cbaea82' +
    '6 f4114ce81d146144c fc129c49b6b59228f f4126e34ad56c7fbe fc1237b601' +
    '1d9fbfc f410aa0c206e00e00 f40f9e728d4f7f940 f411fa6c562fa0bbc fc12' +
    'd4fdec1ed109c fc124d285d46df1f6 f411a31229e4f8ab8 f4115e6ffe9561e5' +
    '8 fc1143e553114b5a8 f41176a81b266250c fc12b2bae4ca17df2 fc127316d7' +
    '138ec67 fc12b80872b7006c9|f428b3a4901a9f04b',
    'sumprod|fc12b80872b7006c9 fc127316d7138ec67 fc12b2bae4ca17df2 f411' +
    '76a81b266250c fc1143e553114b5a8 f4115e6ffe9561e58 f411a31229e4f8ab' +
    '8 fc124d285d46df1f6 fc12d4fdec1ed109c f411fa6c562fa0bbc f40f9e728d' +
    '4f7f940 f410aa0c206e00e00 fc1237b6011d9fbfc f4126e34ad56c7fbe fc12' +
    '9c49b6b59228f f4114ce81d146144c fc125eeb7cbaea826/f412b80872b7006c' +
    '9 f4127316d7138ec67 f412b2bae4ca17df2 fc1176a81b266250c f41143e553' +
    '114b5a8 fc115e6ffe9561e58 fc11a31229e4f8ab8 f4124d285d46df1f6 f412' +
    'd4fdec1ed109c fc11fa6c562fa0bbc fc0f9e728d4f7f940 fc10aa0c206e00e0' +
    '0 f41237b6011d9fbfc fc126e34ad56c7fbe f4129c49b6b59228f fc114ce81d' +
    '146144c f4125eeb7cbaea826|fc298ae27964b2a2c',
    'hypots|f40d9b02a32443440 fc1221f00c19740f6 fc11e071f7371bb2b f4109' +
    'baf30342f370 fc124afd1ec4fb0e6 fc1039a32c6d1c078 f411abf7a87bff82c' +
    ' fc0fcd54121f4b0d8 fc1246d3e3cb9cc42 fc126d4b054e5516e fc12280a2c5' +
    '59508d f412a7c99560fa0c6 f4121aa8be237eca8 f411cddf80a0ffa58 f4114' +
    'f51b40f389ec f4111f09a5b9ccad8 f4123606d7bf79b5a|f414068bcacc22585',
    'fsum|f40d9b02a32443440 fc1221f00c19740f6 fc11e071f7371bb2b f4109ba' +
    'f30342f370 fc124afd1ec4fb0e6 fc1039a32c6d1c078 f411abf7a87bff82c f' +
    'c0fcd54121f4b0d8 fc1246d3e3cb9cc42 fc126d4b054e5516e fc12280a2c559' +
    '508d f412a7c99560fa0c6 f4121aa8be237eca8 f411cddf80a0ffa58 f4114f5' +
    '1b40f389ec f4111f09a5b9ccad8 f4123606d7bf79b5a|fc108430edae463f6',
    'prod|f40d9b02a32443440 fc1221f00c19740f6 fc11e071f7371bb2b f4109ba' +
    'f30342f370 fc124afd1ec4fb0e6 fc1039a32c6d1c078 f411abf7a87bff82c f' +
    'c0fcd54121f4b0d8 fc1246d3e3cb9cc42 fc126d4b054e5516e fc12280a2c559' +
    '508d f412a7c99560fa0c6 f4121aa8be237eca8 f411cddf80a0ffa58 f4114f5' +
    '1b40f389ec f4111f09a5b9ccad8 f4123606d7bf79b5a|f5394395cb12733d8',
    'dist|f40d9b02a32443440 fc1221f00c19740f6 fc11e071f7371bb2b f4109ba' +
    'f30342f370 fc124afd1ec4fb0e6 fc1039a32c6d1c078 f411abf7a87bff82c f' +
    'c0fcd54121f4b0d8 fc1246d3e3cb9cc42 fc126d4b054e5516e fc12280a2c559' +
    '508d f412a7c99560fa0c6 f4121aa8be237eca8 f411cddf80a0ffa58 f4114f5' +
    '1b40f389ec f4111f09a5b9ccad8 f4123606d7bf79b5a/f3c78c13a0e4efd2b f' +
    '3de00c113b9980f0 f9327748618280306 f3a64a95ba4859b8a f9d96b91f3a6c' +
    '0779 f4042dae4e672917e fc0f248015fa5ee40 f40434fc0a384032c f4034d4' +
    '9c33dcb0e0 fc042eceb5038afaa fe70f6afbf37eabd9 fbc151145ab158f45 f' +
    '40f0df7f4d4f9530 f3f7cfa05aa3d0710 fce059c88a4d1ca00 f3edaa93adf14' +
    'e06c f40a57065c655eb00|f670f6afbf37eabd9',
    'dist|f40d9b02a32443440 fc1221f00c19740f6 fc11e071f7371bb2b f4109ba' +
    'f30342f370 fc124afd1ec4fb0e6 fc1039a32c6d1c078 f411abf7a87bff82c f' +
    'c0fcd54121f4b0d8 fc1246d3e3cb9cc42 fc126d4b054e5516e fc12280a2c559' +
    '508d f412a7c99560fa0c6 f4121aa8be237eca8 f411cddf80a0ffa58 f4114f5' +
    '1b40f389ec f4111f09a5b9ccad8 f4123606d7bf79b5a/fc1221f00c19740f6 f' +
    'c11e071f7371bb2b f4109baf30342f370 fc124afd1ec4fb0e6 fc1039a32c6d1' +
    'c078 f411abf7a87bff82c fc0fcd54121f4b0d8 fc1246d3e3cb9cc42 fc126d4' +
    'b054e5516e fc12280a2c559508d f412a7c99560fa0c6 f4121aa8be237eca8 f' +
    '411cddf80a0ffa58 f4114f51b40f389ec f4111f09a5b9ccad8 f4123606d7bf7' +
    '9b5a f40d9b02a32443440|f41423e826e5d5d7f',
    'sumprod|f40d9b02a32443440 fc1221f00c19740f6 fc11e071f7371bb2b f410' +
    '9baf30342f370 fc124afd1ec4fb0e6 fc1039a32c6d1c078 f411abf7a87bff82' +
    'c fc0fcd54121f4b0d8 fc1246d3e3cb9cc42 fc126d4b054e5516e fc12280a2c' +
    '559508d f412a7c99560fa0c6 f4121aa8be237eca8 f411cddf80a0ffa58 f411' +
    '4f51b40f389ec f4111f09a5b9ccad8 f4123606d7bf79b5a/f3c78c13a0e4efd2' +
    'b f3de00c113b9980f0 f9327748618280306 f3a64a95ba4859b8a f9d96b91f3' +
    'a6c0779 f4042dae4e672917e fc0f248015fa5ee40 f40434fc0a384032c f403' +
    '4d49c33dcb0e0 fc042eceb5038afaa fe70f6afbf37eabd9 fbc151145ab158f4' +
    '5 f40f0df7f4d4f9530 f3f7cfa05aa3d0710 fce059c88a4d1ca00 f3edaa93ad' +
    'f14e06c f40a57065c655eb00|f68422a7978230bc0',
    'sumprod|f40d9b02a32443440 fc1221f00c19740f6 fc11e071f7371bb2b f410' +
    '9baf30342f370 fc124afd1ec4fb0e6 fc1039a32c6d1c078 f411abf7a87bff82' +
    'c fc0fcd54121f4b0d8 fc1246d3e3cb9cc42 fc126d4b054e5516e fc12280a2c' +
    '559508d f412a7c99560fa0c6 f4121aa8be237eca8 f411cddf80a0ffa58 f411' +
    '4f51b40f389ec f4111f09a5b9ccad8 f4123606d7bf79b5a/f4123606d7bf79b5' +
    'a f4111f09a5b9ccad8 f4114f51b40f389ec f411cddf80a0ffa58 f4121aa8be' +
    '237eca8 f412a7c99560fa0c6 fc12280a2c559508d fc126d4b054e5516e fc12' +
    '46d3e3cb9cc42 fc0fcd54121f4b0d8 f411abf7a87bff82c fc1039a32c6d1c07' +
    '8 fc124afd1ec4fb0e6 f4109baf30342f370 fc11e071f7371bb2b fc1221f00c' +
    '19740f6 f40d9b02a32443440|fc274ba2a5afb7885',
    'sumprod|f40d9b02a32443440 fc1221f00c19740f6 fc11e071f7371bb2b f410' +
    '9baf30342f370 fc124afd1ec4fb0e6 fc1039a32c6d1c078 f411abf7a87bff82' +
    'c fc0fcd54121f4b0d8 fc1246d3e3cb9cc42 fc126d4b054e5516e fc12280a2c' +
    '559508d f412a7c99560fa0c6 f4121aa8be237eca8 f411cddf80a0ffa58 f411' +
    '4f51b40f389ec f4111f09a5b9ccad8 f4123606d7bf79b5a/fc0d9b02a3244344' +
    '0 f41221f00c19740f6 f411e071f7371bb2b fc109baf30342f370 f4124afd1e' +
    'c4fb0e6 f41039a32c6d1c078 fc11abf7a87bff82c f40fcd54121f4b0d8 f412' +
    '46d3e3cb9cc42 f4126d4b054e5516e f412280a2c559508d fc12a7c99560fa0c' +
    '6 fc121aa8be237eca8 fc11cddf80a0ffa58 fc114f51b40f389ec fc111f09a5' +
    'b9ccad8 fc123606d7bf79b5a|fc290d426f6fb0a0f',
    'hypots|f401e36be8c21ed90 fc00950a7f90af9a0 f4030d2f905286da8 f402d' +
    '8023ff12c290 fc02a65e5691eff50 fc03fc8fd314966d9 f403efc5b6e7448b4' +
    ' f4043312aaeca1c68 f40355fe4c78d6e4a fc03c88bc9318b67a fc03a00c49d' +
    'ecb284 fbfe531d08f2d9900 fc0270cc353d04fb8 fc0023c0a287532c0 fc043' +
    'bbbd9eafec96 f401d5a2c303ea610 f40408244d59cb132 fc009454cdaebce10' +
    ' fc03dcf5faa72267a fc02ac678d24f08f4 fc03875e8aae9a13f fc041891d00' +
    'c38d60 fc03ff5561838c457 fc01cccd6ef66a490 fc0404c9f2739d4b5 f4039' +
    '0b1d56f5033c f4026b1127b5a9058 f402cfdbf62227878 fc03141c8d2b05683' +
    ' f4041b0d30807a284 fc0404efd053c6a9c f401de30923284038 fc035bece4e' +
    'b72041 f403353c5b1e85094 fc040c1e153629630 fbfca843eff521800 fc03e' +
    '79c83f9ee416 f4040969a2bb515f2 f4014709d3ce7ff08 f4013c41450cc0930' +
    '|f406269e56b17c845',
    'fsum|f401e36be8c21ed90 fc00950a7f90af9a0 f4030d2f905286da8 f402d80' +
    '23ff12c290 fc02a65e5691eff50 fc03fc8fd314966d9 f403efc5b6e7448b4 f' +
    '4043312aaeca1c68 f40355fe4c78d6e4a fc03c88bc9318b67a fc03a00c49dec' +
    'b284 fbfe531d08f2d9900 fc0270cc353d04fb8 fc0023c0a287532c0 fc043bb' +
    'bd9eafec96 f401d5a2c303ea610 f40408244d59cb132 fc009454cdaebce10 f' +
    'c03dcf5faa72267a fc02ac678d24f08f4 fc03875e8aae9a13f fc041891d00c3' +
    '8d60 fc03ff5561838c457 fc01cccd6ef66a490 fc0404c9f2739d4b5 f40390b' +
    '1d56f5033c f4026b1127b5a9058 f402cfdbf62227878 fc03141c8d2b05683 f' +
    '4041b0d30807a284 fc0404efd053c6a9c f401de30923284038 fc035bece4eb7' +
    '2041 f403353c5b1e85094 fc040c1e153629630 fbfca843eff521800 fc03e79' +
    'c83f9ee416 f4040969a2bb515f2 f4014709d3ce7ff08 f4013c41450cc0930|f' +
    'c061f1e9fae3633a',
    'prod|f401e36be8c21ed90 fc00950a7f90af9a0 f4030d2f905286da8 f402d80' +
    '23ff12c290 fc02a65e5691eff50 fc03fc8fd314966d9 f403efc5b6e7448b4 f' +
    '4043312aaeca1c68 f40355fe4c78d6e4a fc03c88bc9318b67a fc03a00c49dec' +
    'b284 fbfe531d08f2d9900 fc0270cc353d04fb8 fc0023c0a287532c0 fc043bb' +
    'bd9eafec96 f401d5a2c303ea610 f40408244d59cb132 fc009454cdaebce10 f' +
    'c03dcf5faa72267a fc02ac678d24f08f4 fc03875e8aae9a13f fc041891d00c3' +
    '8d60 fc03ff5561838c457 fc01cccd6ef66a490 fc0404c9f2739d4b5 f40390b' +
    '1d56f5033c f4026b1127b5a9058 f402cfdbf62227878 fc03141c8d2b05683 f' +
    '4041b0d30807a284 fc0404efd053c6a9c f401de30923284038 fc035bece4eb7' +
    '2041 f403353c5b1e85094 fc040c1e153629630 fbfca843eff521800 fc03e79' +
    'c83f9ee416 f4040969a2bb515f2 f4014709d3ce7ff08 f4013c41450cc0930|f' +
    'c9603653887b7559',
    'dist|f401e36be8c21ed90 fc00950a7f90af9a0 f4030d2f905286da8 f402d80' +
    '23ff12c290 fc02a65e5691eff50 fc03fc8fd314966d9 f403efc5b6e7448b4 f' +
    '4043312aaeca1c68 f40355fe4c78d6e4a fc03c88bc9318b67a fc03a00c49dec' +
    'b284 fbfe531d08f2d9900 fc0270cc353d04fb8 fc0023c0a287532c0 fc043bb' +
    'bd9eafec96 f401d5a2c303ea610 f40408244d59cb132 fc009454cdaebce10 f' +
    'c03dcf5faa72267a fc02ac678d24f08f4 fc03875e8aae9a13f fc041891d00c3' +
    '8d60 fc03ff5561838c457 fc01cccd6ef66a490 fc0404c9f2739d4b5 f40390b' +
    '1d56f5033c f4026b1127b5a9058 f402cfdbf62227878 fc03141c8d2b05683 f' +
    '4041b0d30807a284 fc0404efd053c6a9c f401de30923284038 fc035bece4eb7' +
    '2041 f403353c5b1e85094 fc040c1e153629630 fbfca843eff521800 fc03e79' +
    'c83f9ee416 f4040969a2bb515f2 f4014709d3ce7ff08 f4013c41450cc0930/f' +
    'bda3050919714bc4 fc12e16653d6afa3f fd745cfec8b50d6c8 f3f7ccd80e6ec' +
    'c524 f1801098586246542 f40363198ae7fa84e fc03fcfdd4dc13dc8 f403b7d' +
    '352b09b808 f8977862358d168b8 f3cc392c4217c4ccb fc01925454b9e6800 f' +
    '404063107c85d1a6 f41231424da7724d0 f3dd24efe5d30c6f8 fbaa8e87d1331' +
    'a159 f4034b56031ebb954 f4031f69ee7ae8af4 fe2842a760b77930e fc0234f' +
    '0287ec705c f40397ceb50a9693c fc107d4c1caeac74c fc11fd284ebee4a94 f' +
    '3cf28be0cab115c8 f3e3f926881c39b15 f3f4a928efb055f9a f412c4c425b1c' +
    'd07e fc0317eae34f16732 f41177b1675239d1c fc0f251de5217d3f8 fc0424b' +
    '6410a76b93 f3eb0588de249d9a1 f402a011b9ccadca8 f06aac1c6521d7eb6 f' +
    '40ccff7aad8f5f80 f3d2a60bbdcc87a47 fc00a2001fd043100 f40311f09a679' +
    '9600 f3e83090027cdd496 fc032e7fc1fc3f675 f3cce2ae06f5a588b|f62842a' +
    '760b77930e',
    'dist|f401e36be8c21ed90 fc00950a7f90af9a0 f4030d2f905286da8 f402d80' +
    '23ff12c290 fc02a65e5691eff50 fc03fc8fd314966d9 f403efc5b6e7448b4 f' +
    '4043312aaeca1c68 f40355fe4c78d6e4a fc03c88bc9318b67a fc03a00c49dec' +
    'b284 fbfe531d08f2d9900 fc0270cc353d04fb8 fc0023c0a287532c0 fc043bb' +
    'bd9eafec96 f401d5a2c303ea610 f40408244d59cb132 fc009454cdaebce10 f' +
    'c03dcf5faa72267a fc02ac678d24f08f4 fc03875e8aae9a13f fc041891d00c3' +
    '8d60 fc03ff5561838c457 fc01cccd6ef66a490 fc0404c9f2739d4b5 f40390b' +
    '1d56f5033c f4026b1127b5a9058 f402cfdbf62227878 fc03141c8d2b05683 f' +
    '4041b0d30807a284 fc0404efd053c6a9c f401de30923284038 fc035bece4eb7' +
    '2041 f403353c5b1e85094 fc040c1e153629630 fbfca843eff521800 fc03e79' +
    'c83f9ee416 f4040969a2bb515f2 f4014709d3ce7ff08 f4013c41450cc0930/f' +
    'c00950a7f90af9a0 f4030d2f905286da8 f402d8023ff12c290 fc02a65e5691e' +
    'ff50 fc03fc8fd314966d9 f403efc5b6e7448b4 f4043312aaeca1c68 f40355f' +
    'e4c78d6e4a fc03c88bc9318b67a fc03a00c49decb284 fbfe531d08f2d9900 f' +
    'c0270cc353d04fb8 fc0023c0a287532c0 fc043bbbd9eafec96 f401d5a2c303e' +
    'a610 f40408244d59cb132 fc009454cdaebce10 fc03dcf5faa72267a fc02ac6' +
    '78d24f08f4 fc03875e8aae9a13f fc041891d00c38d60 fc03ff5561838c457 f' +
    'c01cccd6ef66a490 fc0404c9f2739d4b5 f40390b1d56f5033c f4026b1127b5a' +
    '9058 f402cfdbf62227878 fc03141c8d2b05683 f4041b0d30807a284 fc0404e' +
    'fd053c6a9c f401de30923284038 fc035bece4eb72041 f403353c5b1e85094 f' +
    'c040c1e153629630 fbfca843eff521800 fc03e79c83f9ee416 f4040969a2bb5' +
    '15f2 f4014709d3ce7ff08 f4013c41450cc0930 f401e36be8c21ed90|f4069ee' +
    '1f79f611cb',
    'sumprod|f401e36be8c21ed90 fc00950a7f90af9a0 f4030d2f905286da8 f402' +
    'd8023ff12c290 fc02a65e5691eff50 fc03fc8fd314966d9 f403efc5b6e7448b' +
    '4 f4043312aaeca1c68 f40355fe4c78d6e4a fc03c88bc9318b67a fc03a00c49' +
    'decb284 fbfe531d08f2d9900 fc0270cc353d04fb8 fc0023c0a287532c0 fc04' +
    '3bbbd9eafec96 f401d5a2c303ea610 f40408244d59cb132 fc009454cdaebce1' +
    '0 fc03dcf5faa72267a fc02ac678d24f08f4 fc03875e8aae9a13f fc041891d0' +
    '0c38d60 fc03ff5561838c457 fc01cccd6ef66a490 fc0404c9f2739d4b5 f403' +
    '90b1d56f5033c f4026b1127b5a9058 f402cfdbf62227878 fc03141c8d2b0568' +
    '3 f4041b0d30807a284 fc0404efd053c6a9c f401de30923284038 fc035bece4' +
    'eb72041 f403353c5b1e85094 fc040c1e153629630 fbfca843eff521800 fc03' +
    'e79c83f9ee416 f4040969a2bb515f2 f4014709d3ce7ff08 f4013c41450cc093' +
    '0/fbda3050919714bc4 fc12e16653d6afa3f fd745cfec8b50d6c8 f3f7ccd80e' +
    '6ecc524 f1801098586246542 f40363198ae7fa84e fc03fcfdd4dc13dc8 f403' +
    'b7d352b09b808 f8977862358d168b8 f3cc392c4217c4ccb fc01925454b9e680' +
    '0 f404063107c85d1a6 f41231424da7724d0 f3dd24efe5d30c6f8 fbaa8e87d1' +
    '331a159 f4034b56031ebb954 f4031f69ee7ae8af4 fe2842a760b77930e fc02' +
    '34f0287ec705c f40397ceb50a9693c fc107d4c1caeac74c fc11fd284ebee4a9' +
    '4 f3cf28be0cab115c8 f3e3f926881c39b15 f3f4a928efb055f9a f412c4c425' +
    'b1cd07e fc0317eae34f16732 f41177b1675239d1c fc0f251de5217d3f8 fc04' +
    '24b6410a76b93 f3eb0588de249d9a1 f402a011b9ccadca8 f06aac1c6521d7eb' +
    '6 f40ccff7aad8f5f80 f3d2a60bbdcc87a47 fc00a2001fd043100 f40311f09a' +
    '6799600 f3e83090027cdd496 fc032e7fc1fc3f675 f3cce2ae06f5a588b|f629' +
    'fd9b06c98bba1',
    'sumprod|f401e36be8c21ed90 fc00950a7f90af9a0 f4030d2f905286da8 f402' +
    'd8023ff12c290 fc02a65e5691eff50 fc03fc8fd314966d9 f403efc5b6e7448b' +
    '4 f4043312aaeca1c68 f40355fe4c78d6e4a fc03c88bc9318b67a fc03a00c49' +
    'decb284 fbfe531d08f2d9900 fc0270cc353d04fb8 fc0023c0a287532c0 fc04' +
    '3bbbd9eafec96 f401d5a2c303ea610 f40408244d59cb132 fc009454cdaebce1' +
    '0 fc03dcf5faa72267a fc02ac678d24f08f4 fc03875e8aae9a13f fc041891d0' +
    '0c38d60 fc03ff5561838c457 fc01cccd6ef66a490 fc0404c9f2739d4b5 f403' +
    '90b1d56f5033c f4026b1127b5a9058 f402cfdbf62227878 fc03141c8d2b0568' +
    '3 f4041b0d30807a284 fc0404efd053c6a9c f401de30923284038 fc035bece4' +
    'eb72041 f403353c5b1e85094 fc040c1e153629630 fbfca843eff521800 fc03' +
    'e79c83f9ee416 f4040969a2bb515f2 f4014709d3ce7ff08 f4013c41450cc093' +
    '0/f4013c41450cc0930 f4014709d3ce7ff08 f4040969a2bb515f2 fc03e79c83' +
    'f9ee416 fbfca843eff521800 fc040c1e153629630 f403353c5b1e85094 fc03' +
    '5bece4eb72041 f401de30923284038 fc0404efd053c6a9c f4041b0d30807a28' +
    '4 fc03141c8d2b05683 f402cfdbf62227878 f4026b1127b5a9058 f40390b1d5' +
    '6f5033c fc0404c9f2739d4b5 fc01cccd6ef66a490 fc03ff5561838c457 fc04' +
    '1891d00c38d60 fc03875e8aae9a13f fc02ac678d24f08f4 fc03dcf5faa72267' +
    'a fc009454cdaebce10 f40408244d59cb132 f401d5a2c303ea610 fc043bbbd9' +
    'eafec96 fc0023c0a287532c0 fc0270cc353d04fb8 fbfe531d08f2d9900 fc03' +
    'a00c49decb284 fc03c88bc9318b67a f40355fe4c78d6e4a f4043312aaeca1c6' +
    '8 f403efc5b6e7448b4 fc03fc8fd314966d9 fc02a65e5691eff50 f402d8023f' +
    'f12c290 f4030d2f905286da8 fc00950a7f90af9a0 f401e36be8c21ed90|f409' +
    'dfba7d7c0fcba',
    'sumprod|f401e36be8c21ed90 fc00950a7f90af9a0 f4030d2f905286da8 f402' +
    'd8023ff12c290 fc02a65e5691eff50 fc03fc8fd314966d9 f403efc5b6e7448b' +
    '4 f4043312aaeca1c68 f40355fe4c78d6e4a fc03c88bc9318b67a fc03a00c49' +
    'decb284 fbfe531d08f2d9900 fc0270cc353d04fb8 fc0023c0a287532c0 fc04' +
    '3bbbd9eafec96 f401d5a2c303ea610 f40408244d59cb132 fc009454cdaebce1' +
    '0 fc03dcf5faa72267a fc02ac678d24f08f4 fc03875e8aae9a13f fc041891d0' +
    '0c38d60 fc03ff5561838c457 fc01cccd6ef66a490 fc0404c9f2739d4b5 f403' +
    '90b1d56f5033c f4026b1127b5a9058 f402cfdbf62227878 fc03141c8d2b0568' +
    '3 f4041b0d30807a284 fc0404efd053c6a9c f401de30923284038 fc035bece4' +
    'eb72041 f403353c5b1e85094 fc040c1e153629630 fbfca843eff521800 fc03' +
    'e79c83f9ee416 f4040969a2bb515f2 f4014709d3ce7ff08 f4013c41450cc093' +
    '0/fc01e36be8c21ed90 f400950a7f90af9a0 fc030d2f905286da8 fc02d8023f' +
    'f12c290 f402a65e5691eff50 f403fc8fd314966d9 fc03efc5b6e7448b4 fc04' +
    '3312aaeca1c68 fc0355fe4c78d6e4a f403c88bc9318b67a f403a00c49decb28' +
    '4 f3fe531d08f2d9900 f40270cc353d04fb8 f40023c0a287532c0 f4043bbbd9' +
    'eafec96 fc01d5a2c303ea610 fc0408244d59cb132 f4009454cdaebce10 f403' +
    'dcf5faa72267a f402ac678d24f08f4 f403875e8aae9a13f f4041891d00c38d6' +
    '0 f403ff5561838c457 f401cccd6ef66a490 f40404c9f2739d4b5 fc0390b1d5' +
    '6f5033c fc026b1127b5a9058 fc02cfdbf62227878 f403141c8d2b05683 fc04' +
    '1b0d30807a284 f40404efd053c6a9c fc01de30923284038 f4035bece4eb7204' +
    '1 fc03353c5b1e85094 f4040c1e153629630 f3fca843eff521800 f403e79c83' +
    'f9ee416 fc040969a2bb515f2 fc014709d3ce7ff08 fc013c41450cc0930|fc0d' +
    '5310110eca714',
    'hypots|f403646af56304fd2 f403fcca352d4723c f403a85a4042fd898 f4035' +
    '9ce07179b312 fc00ebee27cf030e0 f402e373f04a346c0 fc039a3d4e0d4a42a' +
    ' f402ab343cb3c29a0 f401d3399b85cbb30 fc034201f33c4bc6b f4040a0f6ac' +
    '7c4506 fc03a461569d0c9fc fc035f8e76b60fc30 fc009a023b1f887f0 f4040' +
    'b3963ff3b2fa fc0125448bf91ed20 fc00180c21ff49540 f402b6c2fda894e2c' +
    ' f4042bd3342f6c1d0 f403a087980732090 f4033dc66e4d5e82e f4042622fed' +
    'c1d7fe fc00e100d475b7ae0 f40362681485cd0e4 f402c9a3824ddb684 f4042' +
    '0016fa25418e fc0434e77c4492133 f4030d3ca4f8605f0 fc03ee60c172ad476' +
    ' f4038067d6a04c250 fc042ef0a65082e39 fc0305a3fd885c5be f4034d50b3e' +
    '018488 fc03b1d2bdfa46488 f4041fd21ddce7afc fc000f0635a62a340 fc035' +
    '42702996ba42 fc02db25bb7cb07ea f40274f9a349896c8 fc041359ce6f9eb84' +
    '|f40630364486ab86d',
    'fsum|f403646af56304fd2 f403fcca352d4723c f403a85a4042fd898 f40359c' +
    'e07179b312 fc00ebee27cf030e0 f402e373f04a346c0 fc039a3d4e0d4a42a f' +
    '402ab343cb3c29a0 f401d3399b85cbb30 fc034201f33c4bc6b f4040a0f6ac7c' +
    '4506 fc03a461569d0c9fc fc035f8e76b60fc30 fc009a023b1f887f0 f4040b3' +
    '963ff3b2fa fc0125448bf91ed20 fc00180c21ff49540 f402b6c2fda894e2c f' +
    '4042bd3342f6c1d0 f403a087980732090 f4033dc66e4d5e82e f4042622fedc1' +
    'd7fe fc00e100d475b7ae0 f40362681485cd0e4 f402c9a3824ddb684 f404200' +
    '16fa25418e fc0434e77c4492133 f4030d3ca4f8605f0 fc03ee60c172ad476 f' +
    '4038067d6a04c250 fc042ef0a65082e39 fc0305a3fd885c5be f4034d50b3e01' +
    '8488 fc03b1d2bdfa46488 f4041fd21ddce7afc fc000f0635a62a340 fc03542' +
    '702996ba42 fc02db25bb7cb07ea f40274f9a349896c8 fc041359ce6f9eb84|f' +
    '406725950e1ea065',
    'prod|f403646af56304fd2 f403fcca352d4723c f403a85a4042fd898 f40359c' +
    'e07179b312 fc00ebee27cf030e0 f402e373f04a346c0 fc039a3d4e0d4a42a f' +
    '402ab343cb3c29a0 f401d3399b85cbb30 fc034201f33c4bc6b f4040a0f6ac7c' +
    '4506 fc03a461569d0c9fc fc035f8e76b60fc30 fc009a023b1f887f0 f4040b3' +
    '963ff3b2fa fc0125448bf91ed20 fc00180c21ff49540 f402b6c2fda894e2c f' +
    '4042bd3342f6c1d0 f403a087980732090 f4033dc66e4d5e82e f4042622fedc1' +
    'd7fe fc00e100d475b7ae0 f40362681485cd0e4 f402c9a3824ddb684 f404200' +
    '16fa25418e fc0434e77c4492133 f4030d3ca4f8605f0 fc03ee60c172ad476 f' +
    '4038067d6a04c250 fc042ef0a65082e39 fc0305a3fd885c5be f4034d50b3e01' +
    '8488 fc03b1d2bdfa46488 f4041fd21ddce7afc fc000f0635a62a340 fc03542' +
    '702996ba42 fc02db25bb7cb07ea f40274f9a349896c8 fc041359ce6f9eb84|f' +
    '4a26c4b5a2212910',
    'dist|f403646af56304fd2 f403fcca352d4723c f403a85a4042fd898 f40359c' +
    'e07179b312 fc00ebee27cf030e0 f402e373f04a346c0 fc039a3d4e0d4a42a f' +
    '402ab343cb3c29a0 f401d3399b85cbb30 fc034201f33c4bc6b f4040a0f6ac7c' +
    '4506 fc03a461569d0c9fc fc035f8e76b60fc30 fc009a023b1f887f0 f4040b3' +
    '963ff3b2fa fc0125448bf91ed20 fc00180c21ff49540 f402b6c2fda894e2c f' +
    '4042bd3342f6c1d0 f403a087980732090 f4033dc66e4d5e82e f4042622fedc1' +
    'd7fe fc00e100d475b7ae0 f40362681485cd0e4 f402c9a3824ddb684 f404200' +
    '16fa25418e fc0434e77c4492133 f4030d3ca4f8605f0 fc03ee60c172ad476 f' +
    '4038067d6a04c250 fc042ef0a65082e39 fc0305a3fd885c5be f4034d50b3e01' +
    '8488 fc03b1d2bdfa46488 f4041fd21ddce7afc fc000f0635a62a340 fc03542' +
    '702996ba42 fc02db25bb7cb07ea f40274f9a349896c8 fc041359ce6f9eb84/f' +
    'c03f220355237ed8 f29f3fedc163afa90 fc09a2b275d167e00 fc03c0c6e3509' +
    '9caa fbbc6a605f68c08ee f4033a767665455d0 fc04131a32cb1d50e f410863' +
    '3612efe058 f401255c39c707208 f4030afaa50ad362c fc122c61a28a862d7 f' +
    'c0367630699db62b f404332fce615064a f3c29568ffc08404d f4039376ebfe4' +
    'e4a4 fc0097f614c759660 fbc918cf2ad27070a fbf8e12a621e4ed4d f402caa' +
    '5b58119a48 f78a103ea99339732 fbd37b9fbcb9ab46c f411d0184e20b33dc f' +
    'f8a752f965660234 fdde6422976a07b6c fc034b56cd1cfcf9c fc110cac804c3' +
    'f888 f3ffac4531b628320 f403d9fb762da35d0 f412d8460910de2f0 fbcf589' +
    '3dfda0b5b6 fc03ad9e4d22f8138 f4036b0d76a7f3ef0 f4033b066bfc0d122 f' +
    'ae680881acf39158 f403a56b76072f908 f8470342aedf39ed8 fc027992726e5' +
    '439c f4d70ba4620c046ec f4026ebabb7d0ccd4 f403040797261cbc6|f78acde' +
    'fa1af08092',
    'dist|f403646af56304fd2 f403fcca352d4723c f403a85a4042fd898 f40359c' +
    'e07179b312 fc00ebee27cf030e0 f402e373f04a346c0 fc039a3d4e0d4a42a f' +
    '402ab343cb3c29a0 f401d3399b85cbb30 fc034201f33c4bc6b f4040a0f6ac7c' +
    '4506 fc03a461569d0c9fc fc035f8e76b60fc30 fc009a023b1f887f0 f4040b3' +
    '963ff3b2fa fc0125448bf91ed20 fc00180c21ff49540 f402b6c2fda894e2c f' +
    '4042bd3342f6c1d0 f403a087980732090 f4033dc66e4d5e82e f4042622fedc1' +
    'd7fe fc00e100d475b7ae0 f40362681485cd0e4 f402c9a3824ddb684 f404200' +
    '16fa25418e fc0434e77c4492133 f4030d3ca4f8605f0 fc03ee60c172ad476 f' +
    '4038067d6a04c250 fc042ef0a65082e39 fc0305a3fd885c5be f4034d50b3e01' +
    '8488 fc03b1d2bdfa46488 f4041fd21ddce7afc fc000f0635a62a340 fc03542' +
    '702996ba42 fc02db25bb7cb07ea f40274f9a349896c8 fc041359ce6f9eb84/f' +
    '403fcca352d4723c f403a85a4042fd898 f40359ce07179b312 fc00ebee27cf0' +
    '30e0 f402e373f04a346c0 fc039a3d4e0d4a42a f402ab343cb3c29a0 f401d33' +
    '99b85cbb30 fc034201f33c4bc6b f4040a0f6ac7c4506 fc03a461569d0c9fc f' +
    'c035f8e76b60fc30 fc009a023b1f887f0 f4040b3963ff3b2fa fc0125448bf91' +
    'ed20 fc00180c21ff49540 f402b6c2fda894e2c f4042bd3342f6c1d0 f403a08' +
    '7980732090 f4033dc66e4d5e82e f4042622fedc1d7fe fc00e100d475b7ae0 f' +
    '40362681485cd0e4 f402c9a3824ddb684 f40420016fa25418e fc0434e77c449' +
    '2133 f4030d3ca4f8605f0 fc03ee60c172ad476 f4038067d6a04c250 fc042ef' +
    '0a65082e39 fc0305a3fd885c5be f4034d50b3e018488 fc03b1d2bdfa46488 f' +
    '4041fd21ddce7afc fc000f0635a62a340 fc03542702996ba42 fc02db25bb7cb' +
    '07ea f40274f9a349896c8 fc041359ce6f9eb84 f403646af56304fd2|f406ca9' +
    'b7a4cc5f0a',
    'sumprod|f403646af56304fd2 f403fcca352d4723c f403a85a4042fd898 f403' +
    '59ce07179b312 fc00ebee27cf030e0 f402e373f04a346c0 fc039a3d4e0d4a42' +
    'a f402ab343cb3c29a0 f401d3399b85cbb30 fc034201f33c4bc6b f4040a0f6a' +
    'c7c4506 fc03a461569d0c9fc fc035f8e76b60fc30 fc009a023b1f887f0 f404' +
    '0b3963ff3b2fa fc0125448bf91ed20 fc00180c21ff49540 f402b6c2fda894e2' +
    'c f4042bd3342f6c1d0 f403a087980732090 f4033dc66e4d5e82e f4042622fe' +
    'dc1d7fe fc00e100d475b7ae0 f40362681485cd0e4 f402c9a3824ddb684 f404' +
    '20016fa25418e fc0434e77c4492133 f4030d3ca4f8605f0 fc03ee60c172ad47' +
    '6 f4038067d6a04c250 fc042ef0a65082e39 fc0305a3fd885c5be f4034d50b3' +
    'e018488 fc03b1d2bdfa46488 f4041fd21ddce7afc fc000f0635a62a340 fc03' +
    '542702996ba42 fc02db25bb7cb07ea f40274f9a349896c8 fc041359ce6f9eb8' +
    '4/fc03f220355237ed8 f29f3fedc163afa90 fc09a2b275d167e00 fc03c0c6e3' +
    '5099caa fbbc6a605f68c08ee f4033a767665455d0 fc04131a32cb1d50e f410' +
    '8633612efe058 f401255c39c707208 f4030afaa50ad362c fc122c61a28a862d' +
    '7 fc0367630699db62b f404332fce615064a f3c29568ffc08404d f4039376eb' +
    'fe4e4a4 fc0097f614c759660 fbc918cf2ad27070a fbf8e12a621e4ed4d f402' +
    'caa5b58119a48 f78a103ea99339732 fbd37b9fbcb9ab46c f411d0184e20b33d' +
    'c ff8a752f965660234 fdde6422976a07b6c fc034b56cd1cfcf9c fc110cac80' +
    '4c3f888 f3ffac4531b628320 f403d9fb762da35d0 f412d8460910de2f0 fbcf' +
    '5893dfda0b5b6 fc03ad9e4d22f8138 f4036b0d76a7f3ef0 f4033b066bfc0d12' +
    '2 fae680881acf39158 f403a56b76072f908 f8470342aedf39ed8 fc02799272' +
    '6e5439c f4d70ba4620c046ec f4026ebabb7d0ccd4 f403040797261cbc6|f78f' +
    '094dfd16b7a76',
    'sumprod|f403646af56304fd2 f403fcca352d4723c f403a85a4042fd898 f403' +
    '59ce07179b312 fc00ebee27cf030e0 f402e373f04a346c0 fc039a3d4e0d4a42' +
    'a f402ab343cb3c29a0 f401d3399b85cbb30 fc034201f33c4bc6b f4040a0f6a' +
    'c7c4506 fc03a461569d0c9fc fc035f8e76b60fc30 fc009a023b1f887f0 f404' +
    '0b3963ff3b2fa fc0125448bf91ed20 fc00180c21ff49540 f402b6c2fda894e2' +
    'c f4042bd3342f6c1d0 f403a087980732090 f4033dc66e4d5e82e f4042622fe' +
    'dc1d7fe fc00e100d475b7ae0 f40362681485cd0e4 f402c9a3824ddb684 f404' +
    '20016fa25418e fc0434e77c4492133 f4030d3ca4f8605f0 fc03ee60c172ad47' +
    '6 f4038067d6a04c250 fc042ef0a65082e39 fc0305a3fd885c5be f4034d50b3' +
    'e018488 fc03b1d2bdfa46488 f4041fd21ddce7afc fc000f0635a62a340 fc03' +
    '542702996ba42 fc02db25bb7cb07ea f40274f9a349896c8 fc041359ce6f9eb8' +
    '4/fc041359ce6f9eb84 f40274f9a349896c8 fc02db25bb7cb07ea fc03542702' +
    '996ba42 fc000f0635a62a340 f4041fd21ddce7afc fc03b1d2bdfa46488 f403' +
    '4d50b3e018488 fc0305a3fd885c5be fc042ef0a65082e39 f4038067d6a04c25' +
    '0 fc03ee60c172ad476 f4030d3ca4f8605f0 fc0434e77c4492133 f40420016f' +
    'a25418e f402c9a3824ddb684 f40362681485cd0e4 fc00e100d475b7ae0 f404' +
    '2622fedc1d7fe f4033dc66e4d5e82e f403a087980732090 f4042bd3342f6c1d' +
    '0 f402b6c2fda894e2c fc00180c21ff49540 fc0125448bf91ed20 f4040b3963' +
    'ff3b2fa fc009a023b1f887f0 fc035f8e76b60fc30 fc03a461569d0c9fc f404' +
    '0a0f6ac7c4506 fc034201f33c4bc6b f401d3399b85cbb30 f402ab343cb3c29a' +
    '0 fc039a3d4e0d4a42a f402e373f04a346c0 fc00ebee27cf030e0 f40359ce07' +
    '179b312 f403a85a4042fd898 f403fcca352d4723c f403646af56304fd2|f40c' +
    '45f2a154b8e1d',
    'sumprod|f403646af56304fd2 f403fcca352d4723c f403a85a4042fd898 f403' +
    '59ce07179b312 fc00ebee27cf030e0 f402e373f04a346c0 fc039a3d4e0d4a42' +
    'a f402ab343cb3c29a0 f401d3399b85cbb30 fc034201f33c4bc6b f4040a0f6a' +
    'c7c4506 fc03a461569d0c9fc fc035f8e76b60fc30 fc009a023b1f887f0 f404' +
    '0b3963ff3b2fa fc0125448bf91ed20 fc00180c21ff49540 f402b6c2fda894e2' +
    'c f4042bd3342f6c1d0 f403a087980732090 f4033dc66e4d5e82e f4042622fe' +
    'dc1d7fe fc00e100d475b7ae0 f40362681485cd0e4 f402c9a3824ddb684 f404' +
    '20016fa25418e fc0434e77c4492133 f4030d3ca4f8605f0 fc03ee60c172ad47' +
    '6 f4038067d6a04c250 fc042ef0a65082e39 fc0305a3fd885c5be f4034d50b3' +
    'e018488 fc03b1d2bdfa46488 f4041fd21ddce7afc fc000f0635a62a340 fc03' +
    '542702996ba42 fc02db25bb7cb07ea f40274f9a349896c8 fc041359ce6f9eb8' +
    '4/fc03646af56304fd2 fc03fcca352d4723c fc03a85a4042fd898 fc0359ce07' +
    '179b312 f400ebee27cf030e0 fc02e373f04a346c0 f4039a3d4e0d4a42a fc02' +
    'ab343cb3c29a0 fc01d3399b85cbb30 f4034201f33c4bc6b fc040a0f6ac7c450' +
    '6 f403a461569d0c9fc f4035f8e76b60fc30 f4009a023b1f887f0 fc040b3963' +
    'ff3b2fa f40125448bf91ed20 f400180c21ff49540 fc02b6c2fda894e2c fc04' +
    '2bd3342f6c1d0 fc03a087980732090 fc033dc66e4d5e82e fc042622fedc1d7f' +
    'e f400e100d475b7ae0 fc0362681485cd0e4 fc02c9a3824ddb684 fc0420016f' +
    'a25418e f40434e77c4492133 fc030d3ca4f8605f0 f403ee60c172ad476 fc03' +
    '8067d6a04c250 f4042ef0a65082e39 f40305a3fd885c5be fc034d50b3e01848' +
    '8 f403b1d2bdfa46488 fc041fd21ddce7afc f4000f0635a62a340 f403542702' +
    '996ba42 f402db25bb7cb07ea fc0274f9a349896c8 f4041359ce6f9eb84|fc0d' +
    '6980ee40d2885',
    'hypots|fc043316fa839a669 f4024a8edcaeff2bc fc03a1c47132a32f4 f4035' +
    '06d740423a30 f4042c1bc5e8a03a8 f4036f92a90d674e2 fc03779ee1cdc4f88' +
    ' f4031e9b766a56cb6 f40381fe9ca67decc fc035019b49300147 f4032b9a127' +
    '2cdecc f4043117962daf18c f40414e4737aec414 fc03003f999c0d9af f4041' +
    '6576ce87349a f4032f96eb4ff6b4e fc039fe0a59eeaa27 fc020b10e86592c6a' +
    ' f404120f3c2d3cbd8 f4033c5a7562b8bc2 f4026ee055c3296f8 f404090f6bf' +
    'e4cc5e fc041ee8720376143 f4029826572687f98 f40349a937277d5bc fc042' +
    'dee806954a5e f40109b3d28bf65a0 fc0360277fbaec674 fc03774c7274014f9' +
    ' f4041791357f6706a f403fdf5313a153b0 fc0367f7ecb812a90 f400f09c0e7' +
    'cc91a0 fc017a403da164fe0 fc02c91d5d5a156bc fc02d41528c9a64fa fc02a' +
    '72481aa6a0e2 f403d9b6fccc92b44 fc025a91b3964871a f401ea26c4cf070b8' +
    '|f40633d7922566b90',
    'fsum|fc043316fa839a669 f4024a8edcaeff2bc fc03a1c47132a32f4 f403506' +
    'd740423a30 f4042c1bc5e8a03a8 f4036f92a90d674e2 fc03779ee1cdc4f88 f' +
    '4031e9b766a56cb6 f40381fe9ca67decc fc035019b49300147 f4032b9a1272c' +
    'decc f4043117962daf18c f40414e4737aec414 fc03003f999c0d9af f404165' +
    '76ce87349a f4032f96eb4ff6b4e fc039fe0a59eeaa27 fc020b10e86592c6a f' +
    '404120f3c2d3cbd8 f4033c5a7562b8bc2 f4026ee055c3296f8 f404090f6bfe4' +
    'cc5e fc041ee8720376143 f4029826572687f98 f40349a937277d5bc fc042de' +
    'e806954a5e f40109b3d28bf65a0 fc0360277fbaec674 fc03774c7274014f9 f' +
    '4041791357f6706a f403fdf5313a153b0 fc0367f7ecb812a90 f400f09c0e7cc' +
    '91a0 fc017a403da164fe0 fc02c91d5d5a156bc fc02d41528c9a64fa fc02a72' +
    '481aa6a0e2 f403d9b6fccc92b44 fc025a91b3964871a f401ea26c4cf070b8|f' +
    '40646e38909cda1c',
    'prod|fc043316fa839a669 f4024a8edcaeff2bc fc03a1c47132a32f4 f403506' +
    'd740423a30 f4042c1bc5e8a03a8 f4036f92a90d674e2 fc03779ee1cdc4f88 f' +
    '4031e9b766a56cb6 f40381fe9ca67decc fc035019b49300147 f4032b9a1272c' +
    'decc f4043117962daf18c f40414e4737aec414 fc03003f999c0d9af f404165' +
    '76ce87349a f4032f96eb4ff6b4e fc039fe0a59eeaa27 fc020b10e86592c6a f' +
    '404120f3c2d3cbd8 f4033c5a7562b8bc2 f4026ee055c3296f8 f404090f6bfe4' +
    'cc5e fc041ee8720376143 f4029826572687f98 f40349a937277d5bc fc042de' +
    'e806954a5e f40109b3d28bf65a0 fc0360277fbaec674 fc03774c7274014f9 f' +
    '4041791357f6706a f403fdf5313a153b0 fc0367f7ecb812a90 f400f09c0e7cc' +
    '91a0 fc017a403da164fe0 fc02c91d5d5a156bc fc02d41528c9a64fa fc02a72' +
    '481aa6a0e2 f403d9b6fccc92b44 fc025a91b3964871a f401ea26c4cf070b8|f' +
    'ca92884f106024fa',
    'dist|fc043316fa839a669 f4024a8edcaeff2bc fc03a1c47132a32f4 f403506' +
    'd740423a30 f4042c1bc5e8a03a8 f4036f92a90d674e2 fc03779ee1cdc4f88 f' +
    '4031e9b766a56cb6 f40381fe9ca67decc fc035019b49300147 f4032b9a1272c' +
    'decc f4043117962daf18c f40414e4737aec414 fc03003f999c0d9af f404165' +
    '76ce87349a f4032f96eb4ff6b4e fc039fe0a59eeaa27 fc020b10e86592c6a f' +
    '404120f3c2d3cbd8 f4033c5a7562b8bc2 f4026ee055c3296f8 f404090f6bfe4' +
    'cc5e fc041ee8720376143 f4029826572687f98 f40349a937277d5bc fc042de' +
    'e806954a5e f40109b3d28bf65a0 fc0360277fbaec674 fc03774c7274014f9 f' +
    '4041791357f6706a f403fdf5313a153b0 fc0367f7ecb812a90 f400f09c0e7cc' +
    '91a0 fc017a403da164fe0 fc02c91d5d5a156bc fc02d41528c9a64fa fc02a72' +
    '481aa6a0e2 f403d9b6fccc92b44 fc025a91b3964871a f401ea26c4cf070b8/f' +
    'bfbc318174d99c00 f0616cb189a4e2b74 f403c301388448c04 fc03134d663fc' +
    'f263 f411b7fcbdeb97da0 fc021719452bb1560 f410c9706654197b0 f410440' +
    '4c7002dcb0 f4042613dc0392472 f42f65a8a6cef042d f403515bd6a83bd94 f' +
    'c032db10b6c03541 f401b341be6018ea0 fbb46a90e01a5143c f8a171d06bb53' +
    'd376 fc12ba4cc58baca3c fc0417b9bfe771465 fc0365ac8088b2bb2 f3efa40' +
    '7cf876ab44 f8104baf50399a2e4 fba44d84b101e5b18 f3d03b7e04c0dd2de f' +
    '40250b6e1b7083a0 f1ae9f746809a80c6 fc03dbfc17e5c063a fbb0418ad0952' +
    'e594 ffe0b71a8553c466e f3f04aab4aec1271b fc124502fa6d2fcb0 f4000de' +
    '303bbe0cc0 f410e276dcbb875f8 f4030db7124a0ed98 f403afb4f572b29ec f' +
    '40391b94438aa974 fbe8b8d5ad5ab4689 fb123f99f9d31e071 f3510ec3e5159' +
    '9710 f411c732ef3719040 f3a1719c3e0ebb463 fc040674b7f6435a4|f7e0b71' +
    'a8553c466e',
    'dist|fc043316fa839a669 f4024a8edcaeff2bc fc03a1c47132a32f4 f403506' +
    'd740423a30 f4042c1bc5e8a03a8 f4036f92a90d674e2 fc03779ee1cdc4f88 f' +
    '4031e9b766a56cb6 f40381fe9ca67decc fc035019b49300147 f4032b9a1272c' +
    'decc f4043117962daf18c f40414e4737aec414 fc03003f999c0d9af f404165' +
    '76ce87349a f4032f96eb4ff6b4e fc039fe0a59eeaa27 fc020b10e86592c6a f' +
    '404120f3c2d3cbd8 f4033c5a7562b8bc2 f4026ee055c3296f8 f404090f6bfe4' +
    'cc5e fc041ee8720376143 f4029826572687f98 f40349a937277d5bc fc042de' +
    'e806954a5e f40109b3d28bf65a0 fc0360277fbaec674 fc03774c7274014f9 f' +
    '4041791357f6706a f403fdf5313a153b0 fc0367f7ecb812a90 f400f09c0e7cc' +
    '91a0 fc017a403da164fe0 fc02c91d5d5a156bc fc02d41528c9a64fa fc02a72' +
    '481aa6a0e2 f403d9b6fccc92b44 fc025a91b3964871a f401ea26c4cf070b8/f' +
    '4024a8edcaeff2bc fc03a1c47132a32f4 f403506d740423a30 f4042c1bc5e8a' +
    '03a8 f4036f92a90d674e2 fc03779ee1cdc4f88 f4031e9b766a56cb6 f40381f' +
    'e9ca67decc fc035019b49300147 f4032b9a1272cdecc f4043117962daf18c f' +
    '40414e4737aec414 fc03003f999c0d9af f40416576ce87349a f4032f96eb4ff' +
    '6b4e fc039fe0a59eeaa27 fc020b10e86592c6a f404120f3c2d3cbd8 f4033c5' +
    'a7562b8bc2 f4026ee055c3296f8 f404090f6bfe4cc5e fc041ee8720376143 f' +
    '4029826572687f98 f40349a937277d5bc fc042dee806954a5e f40109b3d28bf' +
    '65a0 fc0360277fbaec674 fc03774c7274014f9 f4041791357f6706a f403fdf' +
    '5313a153b0 fc0367f7ecb812a90 f400f09c0e7cc91a0 fc017a403da164fe0 f' +
    'c02c91d5d5a156bc fc02d41528c9a64fa fc02a72481aa6a0e2 f403d9b6fccc9' +
    '2b44 fc025a91b3964871a f401ea26c4cf070b8 fc043316fa839a669|f406c2d' +
    '803d1dcacd',
    'sumprod|fc043316fa839a669 f4024a8edcaeff2bc fc03a1c47132a32f4 f403' +
    '506d740423a30 f4042c1bc5e8a03a8 f4036f92a90d674e2 fc03779ee1cdc4f8' +
    '8 f4031e9b766a56cb6 f40381fe9ca67decc fc035019b49300147 f4032b9a12' +
    '72cdecc f4043117962daf18c f40414e4737aec414 fc03003f999c0d9af f404' +
    '16576ce87349a f4032f96eb4ff6b4e fc039fe0a59eeaa27 fc020b10e86592c6' +
    'a f404120f3c2d3cbd8 f4033c5a7562b8bc2 f4026ee055c3296f8 f404090f6b' +
    'fe4cc5e fc041ee8720376143 f4029826572687f98 f40349a937277d5bc fc04' +
    '2dee806954a5e f40109b3d28bf65a0 fc0360277fbaec674 fc03774c7274014f' +
    '9 f4041791357f6706a f403fdf5313a153b0 fc0367f7ecb812a90 f400f09c0e' +
    '7cc91a0 fc017a403da164fe0 fc02c91d5d5a156bc fc02d41528c9a64fa fc02' +
    'a72481aa6a0e2 f403d9b6fccc92b44 fc025a91b3964871a f401ea26c4cf070b' +
    '8/fbfbc318174d99c00 f0616cb189a4e2b74 f403c301388448c04 fc03134d66' +
    '3fcf263 f411b7fcbdeb97da0 fc021719452bb1560 f410c9706654197b0 f410' +
    '4404c7002dcb0 f4042613dc0392472 f42f65a8a6cef042d f403515bd6a83bd9' +
    '4 fc032db10b6c03541 f401b341be6018ea0 fbb46a90e01a5143c f8a171d06b' +
    'b53d376 fc12ba4cc58baca3c fc0417b9bfe771465 fc0365ac8088b2bb2 f3ef' +
    'a407cf876ab44 f8104baf50399a2e4 fba44d84b101e5b18 f3d03b7e04c0dd2d' +
    'e f40250b6e1b7083a0 f1ae9f746809a80c6 fc03dbfc17e5c063a fbb0418ad0' +
    '952e594 ffe0b71a8553c466e f3f04aab4aec1271b fc124502fa6d2fcb0 f400' +
    '0de303bbe0cc0 f410e276dcbb875f8 f4030db7124a0ed98 f403afb4f572b29e' +
    'c f40391b94438aa974 fbe8b8d5ad5ab4689 fb123f99f9d31e071 f3510ec3e5' +
    '1599710 f411c732ef3719040 f3a1719c3e0ebb463 fc040674b7f6435a4|ffe2' +
    'c7bee4b2c333d',
    'sumprod|fc043316fa839a669 f4024a8edcaeff2bc fc03a1c47132a32f4 f403' +
    '506d740423a30 f4042c1bc5e8a03a8 f4036f92a90d674e2 fc03779ee1cdc4f8' +
    '8 f4031e9b766a56cb6 f40381fe9ca67decc fc035019b49300147 f4032b9a12' +
    '72cdecc f4043117962daf18c f40414e4737aec414 fc03003f999c0d9af f404' +
    '16576ce87349a f4032f96eb4ff6b4e fc039fe0a59eeaa27 fc020b10e86592c6' +
    'a f404120f3c2d3cbd8 f4033c5a7562b8bc2 f4026ee055c3296f8 f404090f6b' +
    'fe4cc5e fc041ee8720376143 f4029826572687f98 f40349a937277d5bc fc04' +
    '2dee806954a5e f40109b3d28bf65a0 fc0360277fbaec674 fc03774c7274014f' +
    '9 f4041791357f6706a f403fdf5313a153b0 fc0367f7ecb812a90 f400f09c0e' +
    '7cc91a0 fc017a403da164fe0 fc02c91d5d5a156bc fc02d41528c9a64fa fc02' +
    'a72481aa6a0e2 f403d9b6fccc92b44 fc025a91b3964871a f401ea26c4cf070b' +
    '8/f401ea26c4cf070b8 fc025a91b3964871a f403d9b6fccc92b44 fc02a72481' +
    'aa6a0e2 fc02d41528c9a64fa fc02c91d5d5a156bc fc017a403da164fe0 f400' +
    'f09c0e7cc91a0 fc0367f7ecb812a90 f403fdf5313a153b0 f4041791357f6706' +
    'a fc03774c7274014f9 fc0360277fbaec674 f40109b3d28bf65a0 fc042dee80' +
    '6954a5e f40349a937277d5bc f4029826572687f98 fc041ee8720376143 f404' +
    '090f6bfe4cc5e f4026ee055c3296f8 f4033c5a7562b8bc2 f404120f3c2d3cbd' +
    '8 fc020b10e86592c6a fc039fe0a59eeaa27 f4032f96eb4ff6b4e f40416576c' +
    'e87349a fc03003f999c0d9af f40414e4737aec414 f4043117962daf18c f403' +
    '2b9a1272cdecc fc035019b49300147 f40381fe9ca67decc f4031e9b766a56cb' +
    '6 fc03779ee1cdc4f88 f4036f92a90d674e2 f4042c1bc5e8a03a8 f403506d74' +
    '0423a30 fc03a1c47132a32f4 f4024a8edcaeff2bc fc043316fa839a669|fc0b' +
    'f3e0875cc8a67',
    'sumprod|fc043316fa839a669 f4024a8edcaeff2bc fc03a1c47132a32f4 f403' +
    '506d740423a30 f4042c1bc5e8a03a8 f4036f92a90d674e2 fc03779ee1cdc4f8' +
    '8 f4031e9b766a56cb6 f40381fe9ca67decc fc035019b49300147 f4032b9a12' +
    '72cdecc f4043117962daf18c f40414e4737aec414 fc03003f999c0d9af f404' +
    '16576ce87349a f4032f96eb4ff6b4e fc039fe0a59eeaa27 fc020b10e86592c6' +
    'a f404120f3c2d3cbd8 f4033c5a7562b8bc2 f4026ee055c3296f8 f404090f6b' +
    'fe4cc5e fc041ee8720376143 f4029826572687f98 f40349a937277d5bc fc04' +
    '2dee806954a5e f40109b3d28bf65a0 fc0360277fbaec674 fc03774c7274014f' +
    '9 f4041791357f6706a f403fdf5313a153b0 fc0367f7ecb812a90 f400f09c0e' +
    '7cc91a0 fc017a403da164fe0 fc02c91d5d5a156bc fc02d41528c9a64fa fc02' +
    'a72481aa6a0e2 f403d9b6fccc92b44 fc025a91b3964871a f401ea26c4cf070b' +
    '8/f4043316fa839a669 fc024a8edcaeff2bc f403a1c47132a32f4 fc03506d74' +
    '0423a30 fc042c1bc5e8a03a8 fc036f92a90d674e2 f403779ee1cdc4f88 fc03' +
    '1e9b766a56cb6 fc0381fe9ca67decc f4035019b49300147 fc032b9a1272cdec' +
    'c fc043117962daf18c fc0414e4737aec414 f403003f999c0d9af fc0416576c' +
    'e87349a fc032f96eb4ff6b4e f4039fe0a59eeaa27 f4020b10e86592c6a fc04' +
    '120f3c2d3cbd8 fc033c5a7562b8bc2 fc026ee055c3296f8 fc04090f6bfe4cc5' +
    'e f4041ee8720376143 fc029826572687f98 fc0349a937277d5bc f4042dee80' +
    '6954a5e fc0109b3d28bf65a0 f40360277fbaec674 f403774c7274014f9 fc04' +
    '1791357f6706a fc03fdf5313a153b0 f40367f7ecb812a90 fc00f09c0e7cc91a' +
    '0 f4017a403da164fe0 f402c91d5d5a156bc f402d41528c9a64fa f402a72481' +
    'aa6a0e2 fc03d9b6fccc92b44 f4025a91b3964871a fc01ea26c4cf070b8|fc0d' +
    '722ebe0c82a10',
    'hypots|f402a8b9062800228 fc0413d4340319260 fc036f382c27658cd f4034' +
    '7d89c7028bb0 f40315ce494a642e8 fc02c176a6005fb5c fc03761c47fcd655b' +
    ' fc0066a9a6406e7a0 fc03b34b394488642 f40434166b792548c f4043f2c8bc' +
    '39b820 fc03949b8d15a5d8a fbfd65b6cbbbb0e00 fc039a87740ad351a fc02f' +
    'fe8cda948b6e fc01729be7d6b7490 f403764847b6bc204 f4036f3e8caa45d22' +
    ' f4035809850685c00 fc03ad7aaa45dcf6e fc0414ece7ffccfa9 f403f483b3f' +
    '56ea64 f40435afe98450350 fc030b11a8e0c1a68 fc03e4535f4dcfa18 f4043' +
    '526267a5d0f6 f40254704c03c064c fc03afbe54cefa59f f4042ca5cf89140b4' +
    ' f401f7d1803a12860 fc042f3379a897f68 fc01892f7c61590f8 fc03d39b237' +
    '394186 f403b59cdeadf9ed0 fc0212f9c87535f24 f4030d6f678992a00 f402c' +
    '4fc3d816be98 fc0068340a32df950 fc031bd9d1fc8fd60 f40139b3842050530' +
    '|f40633cb2028384eb',
    'fsum|f402a8b9062800228 fc0413d4340319260 fc036f382c27658cd f40347d' +
    '89c7028bb0 f40315ce494a642e8 fc02c176a6005fb5c fc03761c47fcd655b f' +
    'c0066a9a6406e7a0 fc03b34b394488642 f40434166b792548c f4043f2c8bc39' +
    'b820 fc03949b8d15a5d8a fbfd65b6cbbbb0e00 fc039a87740ad351a fc02ffe' +
    '8cda948b6e fc01729be7d6b7490 f403764847b6bc204 f4036f3e8caa45d22 f' +
    '4035809850685c00 fc03ad7aaa45dcf6e fc0414ece7ffccfa9 f403f483b3f56' +
    'ea64 f40435afe98450350 fc030b11a8e0c1a68 fc03e4535f4dcfa18 f404352' +
    '6267a5d0f6 f40254704c03c064c fc03afbe54cefa59f f4042ca5cf89140b4 f' +
    '401f7d1803a12860 fc042f3379a897f68 fc01892f7c61590f8 fc03d39b23739' +
    '4186 f403b59cdeadf9ed0 fc0212f9c87535f24 f4030d6f678992a00 f402c4f' +
    'c3d816be98 fc0068340a32df950 fc031bd9d1fc8fd60 f40139b3842050530|f' +
    'c024d2fde529dfd4',
    'prod|f402a8b9062800228 fc0413d4340319260 fc036f382c27658cd f40347d' +
    '89c7028bb0 f40315ce494a642e8 fc02c176a6005fb5c fc03761c47fcd655b f' +
    'c0066a9a6406e7a0 fc03b34b394488642 f40434166b792548c f4043f2c8bc39' +
    'b820 fc03949b8d15a5d8a fbfd65b6cbbbb0e00 fc039a87740ad351a fc02ffe' +
    '8cda948b6e fc01729be7d6b7490 f403764847b6bc204 f4036f3e8caa45d22 f' +
    '4035809850685c00 fc03ad7aaa45dcf6e fc0414ece7ffccfa9 f403f483b3f56' +
    'ea64 f40435afe98450350 fc030b11a8e0c1a68 fc03e4535f4dcfa18 f404352' +
    '6267a5d0f6 f40254704c03c064c fc03afbe54cefa59f f4042ca5cf89140b4 f' +
    '401f7d1803a12860 fc042f3379a897f68 fc01892f7c61590f8 fc03d39b23739' +
    '4186 f403b59cdeadf9ed0 fc0212f9c87535f24 f4030d6f678992a00 f402c4f' +
    'c3d816be98 fc0068340a32df950 fc031bd9d1fc8fd60 f40139b3842050530|f' +
    '4a109996104fc619',
    'dist|f402a8b9062800228 fc0413d4340319260 fc036f382c27658cd f40347d' +
    '89c7028bb0 f40315ce494a642e8 fc02c176a6005fb5c fc03761c47fcd655b f' +
    'c0066a9a6406e7a0 fc03b34b394488642 f40434166b792548c f4043f2c8bc39' +
    'b820 fc03949b8d15a5d8a fbfd65b6cbbbb0e00 fc039a87740ad351a fc02ffe' +
    '8cda948b6e fc01729be7d6b7490 f403764847b6bc204 f4036f3e8caa45d22 f' +
    '4035809850685c00 fc03ad7aaa45dcf6e fc0414ece7ffccfa9 f403f483b3f56' +
    'ea64 f40435afe98450350 fc030b11a8e0c1a68 fc03e4535f4dcfa18 f404352' +
    '6267a5d0f6 f40254704c03c064c fc03afbe54cefa59f f4042ca5cf89140b4 f' +
    '401f7d1803a12860 fc042f3379a897f68 fc01892f7c61590f8 fc03d39b23739' +
    '4186 f403b59cdeadf9ed0 fc0212f9c87535f24 f4030d6f678992a00 f402c4f' +
    'c3d816be98 fc0068340a32df950 fc031bd9d1fc8fd60 f40139b3842050530/f' +
    'bb43b75e0b8a34a1 f411454476eb17274 f400f0892243db8e0 f4af42170a215' +
    '04aa f17e96ed2793546ae f3f620abd82872d33 f3ddac25819d339f8 f4109d4' +
    '5396572b68 f3cd0a27fa53db4ed f4128c98287c7be8a fbfe3d9518e35c100 f' +
    '40343228fffdd5cc fc11551bcb5d3e174 f3e39e96397bdf7e0 fc02e198b7f3f' +
    'f1b4 f400f7751b07b0f90 fbea44967accf2e6e fc128ffc774fb67c7 ff25064' +
    'ad4a2f5faf f404247137935ec18 f040a40586ca182c0 f41272f2ba5935fe2 f' +
    '3e246b794ea0288a f52b23a796fcfc079 fc03b251641620e4a f41224ee6ccf8' +
    'c85e fc1295f9c92a6cf46 f401cb2c2ce414750 f412c3cef95da0504 fc03cf5' +
    '5deb0ec226 fbe2a8d0735ed94ce fbb570f8b5a388d2d fbfacd973462cff5a f' +
    'e4c3489273c01ff4 f411774ad842c02f0 f3e34e4189220b1fc f73018bdc0819' +
    'a908 fc12854b831bcd14c f4040e0e1d22dfdd6 f40242db0a49c9824|f73018b' +
    'dc26bb71c3',
    'dist|f402a8b9062800228 fc0413d4340319260 fc036f382c27658cd f40347d' +
    '89c7028bb0 f40315ce494a642e8 fc02c176a6005fb5c fc03761c47fcd655b f' +
    'c0066a9a6406e7a0 fc03b34b394488642 f40434166b792548c f4043f2c8bc39' +
    'b820 fc03949b8d15a5d8a fbfd65b6cbbbb0e00 fc039a87740ad351a fc02ffe' +
    '8cda948b6e fc01729be7d6b7490 f403764847b6bc204 f4036f3e8caa45d22 f' +
    '4035809850685c00 fc03ad7aaa45dcf6e fc0414ece7ffccfa9 f403f483b3f56' +
    'ea64 f40435afe98450350 fc030b11a8e0c1a68 fc03e4535f4dcfa18 f404352' +
    '6267a5d0f6 f40254704c03c064c fc03afbe54cefa59f f4042ca5cf89140b4 f' +
    '401f7d1803a12860 fc042f3379a897f68 fc01892f7c61590f8 fc03d39b23739' +
    '4186 f403b59cdeadf9ed0 fc0212f9c87535f24 f4030d6f678992a00 f402c4f' +
    'c3d816be98 fc0068340a32df950 fc031bd9d1fc8fd60 f40139b3842050530/f' +
    'c0413d4340319260 fc036f382c27658cd f40347d89c7028bb0 f40315ce494a6' +
    '42e8 fc02c176a6005fb5c fc03761c47fcd655b fc0066a9a6406e7a0 fc03b34' +
    'b394488642 f40434166b792548c f4043f2c8bc39b820 fc03949b8d15a5d8a f' +
    'bfd65b6cbbbb0e00 fc039a87740ad351a fc02ffe8cda948b6e fc01729be7d6b' +
    '7490 f403764847b6bc204 f4036f3e8caa45d22 f4035809850685c00 fc03ad7' +
    'aaa45dcf6e fc0414ece7ffccfa9 f403f483b3f56ea64 f40435afe98450350 f' +
    'c030b11a8e0c1a68 fc03e4535f4dcfa18 f4043526267a5d0f6 f40254704c03c' +
    '064c fc03afbe54cefa59f f4042ca5cf89140b4 f401f7d1803a12860 fc042f3' +
    '379a897f68 fc01892f7c61590f8 fc03d39b237394186 f403b59cdeadf9ed0 f' +
    'c0212f9c87535f24 f4030d6f678992a00 f402c4fc3d816be98 fc0068340a32d' +
    'f950 fc031bd9d1fc8fd60 f40139b3842050530 f402a8b9062800228|f406bba' +
    'd66bdc857d',
    'sumprod|f402a8b9062800228 fc0413d4340319260 fc036f382c27658cd f403' +
    '47d89c7028bb0 f40315ce494a642e8 fc02c176a6005fb5c fc03761c47fcd655' +
    'b fc0066a9a6406e7a0 fc03b34b394488642 f40434166b792548c f4043f2c8b' +
    'c39b820 fc03949b8d15a5d8a fbfd65b6cbbbb0e00 fc039a87740ad351a fc02' +
    'ffe8cda948b6e fc01729be7d6b7490 f403764847b6bc204 f4036f3e8caa45d2' +
    '2 f4035809850685c00 fc03ad7aaa45dcf6e fc0414ece7ffccfa9 f403f483b3' +
    'f56ea64 f40435afe98450350 fc030b11a8e0c1a68 fc03e4535f4dcfa18 f404' +
    '3526267a5d0f6 f40254704c03c064c fc03afbe54cefa59f f4042ca5cf89140b' +
    '4 f401f7d1803a12860 fc042f3379a897f68 fc01892f7c61590f8 fc03d39b23' +
    '7394186 f403b59cdeadf9ed0 fc0212f9c87535f24 f4030d6f678992a00 f402' +
    'c4fc3d816be98 fc0068340a32df950 fc031bd9d1fc8fd60 f40139b384205053' +
    '0/fbb43b75e0b8a34a1 f411454476eb17274 f400f0892243db8e0 f4af42170a' +
    '21504aa f17e96ed2793546ae f3f620abd82872d33 f3ddac25819d339f8 f410' +
    '9d45396572b68 f3cd0a27fa53db4ed f4128c98287c7be8a fbfe3d9518e35c10' +
    '0 f40343228fffdd5cc fc11551bcb5d3e174 f3e39e96397bdf7e0 fc02e198b7' +
    'f3ff1b4 f400f7751b07b0f90 fbea44967accf2e6e fc128ffc774fb67c7 ff25' +
    '064ad4a2f5faf f404247137935ec18 f040a40586ca182c0 f41272f2ba5935fe' +
    '2 f3e246b794ea0288a f52b23a796fcfc079 fc03b251641620e4a f41224ee6c' +
    'cf8c85e fc1295f9c92a6cf46 f401cb2c2ce414750 f412c3cef95da0504 fc03' +
    'cf55deb0ec226 fbe2a8d0735ed94ce fbb570f8b5a388d2d fbfacd973462cff5' +
    'a fe4c3489273c01ff4 f411774ad842c02f0 f3e34e4189220b1fc f73018bdc0' +
    '819a908 fc12854b831bcd14c f4040e0e1d22dfdd6 f40242db0a49c9824|f733' +
    'f06b868dcf4eb',
    'sumprod|f402a8b9062800228 fc0413d4340319260 fc036f382c27658cd f403' +
    '47d89c7028bb0 f40315ce494a642e8 fc02c176a6005fb5c fc03761c47fcd655' +
    'b fc0066a9a6406e7a0 fc03b34b394488642 f40434166b792548c f4043f2c8b' +
    'c39b820 fc03949b8d15a5d8a fbfd65b6cbbbb0e00 fc039a87740ad351a fc02' +
    'ffe8cda948b6e fc01729be7d6b7490 f403764847b6bc204 f4036f3e8caa45d2' +
    '2 f4035809850685c00 fc03ad7aaa45dcf6e fc0414ece7ffccfa9 f403f483b3' +
    'f56ea64 f40435afe98450350 fc030b11a8e0c1a68 fc03e4535f4dcfa18 f404' +
    '3526267a5d0f6 f40254704c03c064c fc03afbe54cefa59f f4042ca5cf89140b' +
    '4 f401f7d1803a12860 fc042f3379a897f68 fc01892f7c61590f8 fc03d39b23' +
    '7394186 f403b59cdeadf9ed0 fc0212f9c87535f24 f4030d6f678992a00 f402' +
    'c4fc3d816be98 fc0068340a32df950 fc031bd9d1fc8fd60 f40139b384205053' +
    '0/f40139b3842050530 fc031bd9d1fc8fd60 fc0068340a32df950 f402c4fc3d' +
    '816be98 f4030d6f678992a00 fc0212f9c87535f24 f403b59cdeadf9ed0 fc03' +
    'd39b237394186 fc01892f7c61590f8 fc042f3379a897f68 f401f7d1803a1286' +
    '0 f4042ca5cf89140b4 fc03afbe54cefa59f f40254704c03c064c f404352626' +
    '7a5d0f6 fc03e4535f4dcfa18 fc030b11a8e0c1a68 f40435afe98450350 f403' +
    'f483b3f56ea64 fc0414ece7ffccfa9 fc03ad7aaa45dcf6e f4035809850685c0' +
    '0 f4036f3e8caa45d22 f403764847b6bc204 fc01729be7d6b7490 fc02ffe8cd' +
    'a948b6e fc039a87740ad351a fbfd65b6cbbbb0e00 fc03949b8d15a5d8a f404' +
    '3f2c8bc39b820 f40434166b792548c fc03b34b394488642 fc0066a9a6406e7a' +
    '0 fc03761c47fcd655b fc02c176a6005fb5c f40315ce494a642e8 f40347d89c' +
    '7028bb0 fc036f382c27658cd fc0413d4340319260 f402a8b9062800228|f408' +
    '5f8d5c145bdb3',
    'sumprod|f402a8b9062800228 fc0413d4340319260 fc036f382c27658cd f403' +
    '47d89c7028bb0 f40315ce494a642e8 fc02c176a6005fb5c fc03761c47fcd655' +
    'b fc0066a9a6406e7a0 fc03b34b394488642 f40434166b792548c f4043f2c8b' +
    'c39b820 fc03949b8d15a5d8a fbfd65b6cbbbb0e00 fc039a87740ad351a fc02' +
    'ffe8cda948b6e fc01729be7d6b7490 f403764847b6bc204 f4036f3e8caa45d2' +
    '2 f4035809850685c00 fc03ad7aaa45dcf6e fc0414ece7ffccfa9 f403f483b3' +
    'f56ea64 f40435afe98450350 fc030b11a8e0c1a68 fc03e4535f4dcfa18 f404' +
    '3526267a5d0f6 f40254704c03c064c fc03afbe54cefa59f f4042ca5cf89140b' +
    '4 f401f7d1803a12860 fc042f3379a897f68 fc01892f7c61590f8 fc03d39b23' +
    '7394186 f403b59cdeadf9ed0 fc0212f9c87535f24 f4030d6f678992a00 f402' +
    'c4fc3d816be98 fc0068340a32df950 fc031bd9d1fc8fd60 f40139b384205053' +
    '0/fc02a8b9062800228 f40413d4340319260 f4036f382c27658cd fc0347d89c' +
    '7028bb0 fc0315ce494a642e8 f402c176a6005fb5c f403761c47fcd655b f400' +
    '66a9a6406e7a0 f403b34b394488642 fc0434166b792548c fc043f2c8bc39b82' +
    '0 f403949b8d15a5d8a f3fd65b6cbbbb0e00 f4039a87740ad351a f402ffe8cd' +
    'a948b6e f401729be7d6b7490 fc03764847b6bc204 fc036f3e8caa45d22 fc03' +
    '5809850685c00 f403ad7aaa45dcf6e f40414ece7ffccfa9 fc03f483b3f56ea6' +
    '4 fc0435afe98450350 f4030b11a8e0c1a68 f403e4535f4dcfa18 fc04352626' +
    '7a5d0f6 fc0254704c03c064c f403afbe54cefa59f fc042ca5cf89140b4 fc01' +
    'f7d1803a12860 f4042f3379a897f68 f401892f7c61590f8 f403d39b23739418' +
    '6 fc03b59cdeadf9ed0 f40212f9c87535f24 fc030d6f678992a00 fc02c4fc3d' +
    '816be98 f40068340a32df950 f4031bd9d1fc8fd60 fc0139b3842050530|fc0d' +
    '7210d04c7ae01',
    'hypots|f7f3d46255199e21c f41d6bdf593b73def f5a2415f55a9a5e1a fdcf5' +
    'a4ad5deb5b28 f181f0d0da6899ad9 fc4332e903f1a0daf f3947dc9d4a5439a8' +
    ' fbc351f6f9424da56 f78a3a7ab8bf42146 f4b74fa7ceca19737 fc49fc41a25' +
    '268630 fe761e50cdf064454 f670cb4adfdbc7bc9 ffc33e7da69524eb6 f94e6' +
    'ebbf7201b67c f5e14e2cf87aac18e f87b06931c858b70e f65118d770434a36a' +
    ' f8ec6b4295ab19bb6 fca76d95ee5637ec6 f6ab3996313fee198 f1bacaca09b' +
    'd52e25 f59a46754b88c1208 f84c5ea3df27739ab f889a32d24b229087 f9b89' +
    '368b788466c1 fc30757d4a30cd43c fb3439495be2ee5f5 fcf96ebe3eee51af2' +
    ' ffb3b165cc8a1eb20 f31d7d79ddff060cc ffb222777d5fe9bfe f725bfd74e0' +
    'fe13b9 fa6078376beb84b66 f03d9b4d080c096de fd835e177cbff241d f5291' +
    'cba4147e8250 fdd63b09797605ac6 ffd40a398895d985d f2d15269a3766ac6d' +
    '|f7f3d46255199e21c',
    'fsum|f7f3d46255199e21c f41d6bdf593b73def f5a2415f55a9a5e1a fdcf5a4' +
    'ad5deb5b28 f181f0d0da6899ad9 fc4332e903f1a0daf f3947dc9d4a5439a8 f' +
    'bc351f6f9424da56 f78a3a7ab8bf42146 f4b74fa7ceca19737 fc49fc41a2526' +
    '8630 fe761e50cdf064454 f670cb4adfdbc7bc9 ffc33e7da69524eb6 f94e6eb' +
    'bf7201b67c f5e14e2cf87aac18e f87b06931c858b70e f65118d770434a36a f' +
    '8ec6b4295ab19bb6 fca76d95ee5637ec6 f6ab3996313fee198 f1bacaca09bd5' +
    '2e25 f59a46754b88c1208 f84c5ea3df27739ab f889a32d24b229087 f9b8936' +
    '8b788466c1 fc30757d4a30cd43c fb3439495be2ee5f5 fcf96ebe3eee51af2 f' +
    'fb3b165cc8a1eb20 f31d7d79ddff060cc ffb222777d5fe9bfe f725bfd74e0fe' +
    '13b9 fa6078376beb84b66 f03d9b4d080c096de fd835e177cbff241d f5291cb' +
    'a4147e8250 fdd63b09797605ac6 ffd40a398895d985d f2d15269a3766ac6d|f' +
    '7f3d462551789ad7',
    'prod|f7f3d46255199e21c f41d6bdf593b73def f5a2415f55a9a5e1a fdcf5a4' +
    'ad5deb5b28 f181f0d0da6899ad9 fc4332e903f1a0daf f3947dc9d4a5439a8 f' +
    'bc351f6f9424da56 f78a3a7ab8bf42146 f4b74fa7ceca19737 fc49fc41a2526' +
    '8630 fe761e50cdf064454 f670cb4adfdbc7bc9 ffc33e7da69524eb6 f94e6eb' +
    'bf7201b67c f5e14e2cf87aac18e f87b06931c858b70e f65118d770434a36a f' +
    '8ec6b4295ab19bb6 fca76d95ee5637ec6 f6ab3996313fee198 f1bacaca09bd5' +
    '2e25 f59a46754b88c1208 f84c5ea3df27739ab f889a32d24b229087 f9b8936' +
    '8b788466c1 fc30757d4a30cd43c fb3439495be2ee5f5 fcf96ebe3eee51af2 f' +
    'fb3b165cc8a1eb20 f31d7d79ddff060cc ffb222777d5fe9bfe f725bfd74e0fe' +
    '13b9 fa6078376beb84b66 f03d9b4d080c096de fd835e177cbff241d f5291cb' +
    'a4147e8250 fdd63b09797605ac6 ffd40a398895d985d f2d15269a3766ac6d|f' +
    '7ff0000000000000',
    'dist|f7f3d46255199e21c f41d6bdf593b73def f5a2415f55a9a5e1a fdcf5a4' +
    'ad5deb5b28 f181f0d0da6899ad9 fc4332e903f1a0daf f3947dc9d4a5439a8 f' +
    'bc351f6f9424da56 f78a3a7ab8bf42146 f4b74fa7ceca19737 fc49fc41a2526' +
    '8630 fe761e50cdf064454 f670cb4adfdbc7bc9 ffc33e7da69524eb6 f94e6eb' +
    'bf7201b67c f5e14e2cf87aac18e f87b06931c858b70e f65118d770434a36a f' +
    '8ec6b4295ab19bb6 fca76d95ee5637ec6 f6ab3996313fee198 f1bacaca09bd5' +
    '2e25 f59a46754b88c1208 f84c5ea3df27739ab f889a32d24b229087 f9b8936' +
    '8b788466c1 fc30757d4a30cd43c fb3439495be2ee5f5 fcf96ebe3eee51af2 f' +
    'fb3b165cc8a1eb20 f31d7d79ddff060cc ffb222777d5fe9bfe f725bfd74e0fe' +
    '13b9 fa6078376beb84b66 f03d9b4d080c096de fd835e177cbff241d f5291cb' +
    'a4147e8250 fdd63b09797605ac6 ffd40a398895d985d f2d15269a3766ac6d/f' +
    'c121c221e073b462 f3bf77e6611813bac f3a12a7935fae6d22 fbd935f43f5b1' +
    '09ac fbff3377dfdfdc8a0 f403340492cd2f552 f9d6706337d61de11 fc02295' +
    'c843eebb84 f412a1d1308542dfe fc0211bba4ff49594 fbde90df521eb2e37 f' +
    '401a03f1ffb5dfd8 feeb6c1d2fe409367 f4040f3d93d07956a f4043d66a904b' +
    'f1f4 f402836160b7fe310 fc02ebe130b7527a0 fbe5a6ed05047620f f401e47' +
    '677aafeef8 fc10b87a516288264 fbc17a885e3e6725f fc03b6db669dad4a0 f' +
    'c12510cf9c3107f0 fba599870148c7758 f232aef9ef9136cf3 fc81496a73b9c' +
    'd391 fc1144d532b6a2184 f3af1fe6741db7be7 fe5c157831b2c8972 fc0086b' +
    '3d793a33e0 f404151ea828671f8 fc03655f8d74d185e fc00cb4a4dae11b80 f' +
    'deb73ddb46e0942e f4122c1fd3942918e fbb254e896df1aaec fbfe689142113' +
    '3c00 fbc296a12516973f7 fc016bad5fd202d50 f3cc47e2ed9cde1f9|f7f3d46' +
    '255199e21c',
    'dist|f7f3d46255199e21c f41d6bdf593b73def f5a2415f55a9a5e1a fdcf5a4' +
    'ad5deb5b28 f181f0d0da6899ad9 fc4332e903f1a0daf f3947dc9d4a5439a8 f' +
    'bc351f6f9424da56 f78a3a7ab8bf42146 f4b74fa7ceca19737 fc49fc41a2526' +
    '8630 fe761e50cdf064454 f670cb4adfdbc7bc9 ffc33e7da69524eb6 f94e6eb' +
    'bf7201b67c f5e14e2cf87aac18e f87b06931c858b70e f65118d770434a36a f' +
    '8ec6b4295ab19bb6 fca76d95ee5637ec6 f6ab3996313fee198 f1bacaca09bd5' +
    '2e25 f59a46754b88c1208 f84c5ea3df27739ab f889a32d24b229087 f9b8936' +
    '8b788466c1 fc30757d4a30cd43c fb3439495be2ee5f5 fcf96ebe3eee51af2 f' +
    'fb3b165cc8a1eb20 f31d7d79ddff060cc ffb222777d5fe9bfe f725bfd74e0fe' +
    '13b9 fa6078376beb84b66 f03d9b4d080c096de fd835e177cbff241d f5291cb' +
    'a4147e8250 fdd63b09797605ac6 ffd40a398895d985d f2d15269a3766ac6d/f' +
    '41d6bdf593b73def f5a2415f55a9a5e1a fdcf5a4ad5deb5b28 f181f0d0da689' +
    '9ad9 fc4332e903f1a0daf f3947dc9d4a5439a8 fbc351f6f9424da56 f78a3a7' +
    'ab8bf42146 f4b74fa7ceca19737 fc49fc41a25268630 fe761e50cdf064454 f' +
    '670cb4adfdbc7bc9 ffc33e7da69524eb6 f94e6ebbf7201b67c f5e14e2cf87aa' +
    'c18e f87b06931c858b70e f65118d770434a36a f8ec6b4295ab19bb6 fca76d9' +
    '5ee5637ec6 f6ab3996313fee198 f1bacaca09bd52e25 f59a46754b88c1208 f' +
    '84c5ea3df27739ab f889a32d24b229087 f9b89368b788466c1 fc30757d4a30c' +
    'd43c fb3439495be2ee5f5 fcf96ebe3eee51af2 ffb3b165cc8a1eb20 f31d7d7' +
    '9ddff060cc ffb222777d5fe9bfe f725bfd74e0fe13b9 fa6078376beb84b66 f' +
    '03d9b4d080c096de fd835e177cbff241d f5291cba4147e8250 fdd63b0979760' +
    '5ac6 ffd40a398895d985d f2d15269a3766ac6d f7f3d46255199e21c|f7f44b3' +
    '294ace0bd2',
    'sumprod|f7f3d46255199e21c f41d6bdf593b73def f5a2415f55a9a5e1a fdcf' +
    '5a4ad5deb5b28 f181f0d0da6899ad9 fc4332e903f1a0daf f3947dc9d4a5439a' +
    '8 fbc351f6f9424da56 f78a3a7ab8bf42146 f4b74fa7ceca19737 fc49fc41a2' +
    '5268630 fe761e50cdf064454 f670cb4adfdbc7bc9 ffc33e7da69524eb6 f94e' +
    '6ebbf7201b67c f5e14e2cf87aac18e f87b06931c858b70e f65118d770434a36' +
    'a f8ec6b4295ab19bb6 fca76d95ee5637ec6 f6ab3996313fee198 f1bacaca09' +
    'bd52e25 f59a46754b88c1208 f84c5ea3df27739ab f889a32d24b229087 f9b8' +
    '9368b788466c1 fc30757d4a30cd43c fb3439495be2ee5f5 fcf96ebe3eee51af' +
    '2 ffb3b165cc8a1eb20 f31d7d79ddff060cc ffb222777d5fe9bfe f725bfd74e' +
    '0fe13b9 fa6078376beb84b66 f03d9b4d080c096de fd835e177cbff241d f529' +
    '1cba4147e8250 fdd63b09797605ac6 ffd40a398895d985d f2d15269a3766ac6' +
    'd/fc121c221e073b462 f3bf77e6611813bac f3a12a7935fae6d22 fbd935f43f' +
    '5b109ac fbff3377dfdfdc8a0 f403340492cd2f552 f9d6706337d61de11 fc02' +
    '295c843eebb84 f412a1d1308542dfe fc0211bba4ff49594 fbde90df521eb2e3' +
    '7 f401a03f1ffb5dfd8 feeb6c1d2fe409367 f4040f3d93d07956a f4043d66a9' +
    '04bf1f4 f402836160b7fe310 fc02ebe130b7527a0 fbe5a6ed05047620f f401' +
    'e47677aafeef8 fc10b87a516288264 fbc17a885e3e6725f fc03b6db669dad4a' +
    '0 fc12510cf9c3107f0 fba599870148c7758 f232aef9ef9136cf3 fc81496a73' +
    'b9cd391 fc1144d532b6a2184 f3af1fe6741db7be7 fe5c157831b2c8972 fc00' +
    '86b3d793a33e0 f404151ea828671f8 fc03655f8d74d185e fc00cb4a4dae11b8' +
    '0 fdeb73ddb46e0942e f4122c1fd3942918e fbb254e896df1aaec fbfe689142' +
    '1133c00 fbc296a12516973f7 fc016bad5fd202d50 f3cc47e2ed9cde1f9|ffff' +
    '0000000000000',
    'sumprod|f7f3d46255199e21c f41d6bdf593b73def f5a2415f55a9a5e1a fdcf' +
    '5a4ad5deb5b28 f181f0d0da6899ad9 fc4332e903f1a0daf f3947dc9d4a5439a' +
    '8 fbc351f6f9424da56 f78a3a7ab8bf42146 f4b74fa7ceca19737 fc49fc41a2' +
    '5268630 fe761e50cdf064454 f670cb4adfdbc7bc9 ffc33e7da69524eb6 f94e' +
    '6ebbf7201b67c f5e14e2cf87aac18e f87b06931c858b70e f65118d770434a36' +
    'a f8ec6b4295ab19bb6 fca76d95ee5637ec6 f6ab3996313fee198 f1bacaca09' +
    'bd52e25 f59a46754b88c1208 f84c5ea3df27739ab f889a32d24b229087 f9b8' +
    '9368b788466c1 fc30757d4a30cd43c fb3439495be2ee5f5 fcf96ebe3eee51af' +
    '2 ffb3b165cc8a1eb20 f31d7d79ddff060cc ffb222777d5fe9bfe f725bfd74e' +
    '0fe13b9 fa6078376beb84b66 f03d9b4d080c096de fd835e177cbff241d f529' +
    '1cba4147e8250 fdd63b09797605ac6 ffd40a398895d985d f2d15269a3766ac6' +
    'd/f2d15269a3766ac6d ffd40a398895d985d fdd63b09797605ac6 f5291cba41' +
    '47e8250 fd835e177cbff241d f03d9b4d080c096de fa6078376beb84b66 f725' +
    'bfd74e0fe13b9 ffb222777d5fe9bfe f31d7d79ddff060cc ffb3b165cc8a1eb2' +
    '0 fcf96ebe3eee51af2 fb3439495be2ee5f5 fc30757d4a30cd43c f9b89368b7' +
    '88466c1 f889a32d24b229087 f84c5ea3df27739ab f59a46754b88c1208 f1ba' +
    'caca09bd52e25 f6ab3996313fee198 fca76d95ee5637ec6 f8ec6b4295ab19bb' +
    '6 f65118d770434a36a f87b06931c858b70e f5e14e2cf87aac18e f94e6ebbf7' +
    '201b67c ffc33e7da69524eb6 f670cb4adfdbc7bc9 fe761e50cdf064454 fc49' +
    'fc41a25268630 f4b74fa7ceca19737 f78a3a7ab8bf42146 fbc351f6f9424da5' +
    '6 f3947dc9d4a5439a8 fc4332e903f1a0daf f181f0d0da6899ad9 fdcf5a4ad5' +
    'deb5b28 f5a2415f55a9a5e1a f41d6bdf593b73def f7f3d46255199e21c|ffff' +
    '0000000000000',
    'sumprod|f7f3d46255199e21c f41d6bdf593b73def f5a2415f55a9a5e1a fdcf' +
    '5a4ad5deb5b28 f181f0d0da6899ad9 fc4332e903f1a0daf f3947dc9d4a5439a' +
    '8 fbc351f6f9424da56 f78a3a7ab8bf42146 f4b74fa7ceca19737 fc49fc41a2' +
    '5268630 fe761e50cdf064454 f670cb4adfdbc7bc9 ffc33e7da69524eb6 f94e' +
    '6ebbf7201b67c f5e14e2cf87aac18e f87b06931c858b70e f65118d770434a36' +
    'a f8ec6b4295ab19bb6 fca76d95ee5637ec6 f6ab3996313fee198 f1bacaca09' +
    'bd52e25 f59a46754b88c1208 f84c5ea3df27739ab f889a32d24b229087 f9b8' +
    '9368b788466c1 fc30757d4a30cd43c fb3439495be2ee5f5 fcf96ebe3eee51af' +
    '2 ffb3b165cc8a1eb20 f31d7d79ddff060cc ffb222777d5fe9bfe f725bfd74e' +
    '0fe13b9 fa6078376beb84b66 f03d9b4d080c096de fd835e177cbff241d f529' +
    '1cba4147e8250 fdd63b09797605ac6 ffd40a398895d985d f2d15269a3766ac6' +
    'd/fff3d46255199e21c fc1d6bdf593b73def fda2415f55a9a5e1a f5cf5a4ad5' +
    'deb5b28 f981f0d0da6899ad9 f44332e903f1a0daf fb947dc9d4a5439a8 f3c3' +
    '51f6f9424da56 ff8a3a7ab8bf42146 fcb74fa7ceca19737 f449fc41a2526863' +
    '0 f6761e50cdf064454 fe70cb4adfdbc7bc9 f7c33e7da69524eb6 f14e6ebbf7' +
    '201b67c fde14e2cf87aac18e f07b06931c858b70e fe5118d770434a36a f0ec' +
    '6b4295ab19bb6 f4a76d95ee5637ec6 feab3996313fee198 f9bacaca09bd52e2' +
    '5 fd9a46754b88c1208 f04c5ea3df27739ab f089a32d24b229087 f1b89368b7' +
    '88466c1 f430757d4a30cd43c f33439495be2ee5f5 f4f96ebe3eee51af2 f7b3' +
    'b165cc8a1eb20 fb1d7d79ddff060cc f7b222777d5fe9bfe ff25bfd74e0fe13b' +
    '9 f26078376beb84b66 f83d9b4d080c096de f5835e177cbff241d fd291cba41' +
    '47e8250 f5d63b09797605ac6 f7d40a398895d985d fad15269a3766ac6d|ffff' +
    '0000000000000',
    'hypots|fd9d78a77d040ff9e f6350ae69d8fb425a fac3afe2ca1c854fd fb69f' +
    '418ac5ad2ddf f79724f881ce07cca f6d9776546d138d74 f924516614df89bfc' +
    ' f502e3cf71a8a4173 f17f3712f2c4ab1b6 fed35a685447be3ea f5507b036fd' +
    '845fae fcb06a31c450d17f6 fd0f35cb7e1f9c3a6 f6e5dd088ada9bcf4 fbd57' +
    '7ceb1d02d50d fb7d0c581406f231c f6ab495cbf713c188 f37a3d64de8d80191' +
    ' f2bc2b68002b130b6 fcc55f71532885008 f5fc11fc857dd4cdb f1cb6d0983b' +
    'c87025 f421c3533c6f9920b f996c36bb80cddc91 fe956e8428eedbc24 fb0f0' +
    '1154c3bff0f7 fcdd16f9f0ce80005 ff59526b124044706 f1b413f3b7f6e4036' +
    ' f6a0c939790368009 fa3e266d3ea320eda f67281b77f3146f07 fb36ef2bb32' +
    '9b5b8e f3956b0b55f336a84 fe1cace020ef621ad f8bf4bf773fba651d f91a6' +
    'fde58e46d9d4 fb005117e3b7d69aa f2c5562ad24e76bc7 fd1632720d3046712' +
    '|f79724f881ce07cca',
    'fsum|fd9d78a77d040ff9e f6350ae69d8fb425a fac3afe2ca1c854fd fb69f41' +
    '8ac5ad2ddf f79724f881ce07cca f6d9776546d138d74 f924516614df89bfc f' +
    '502e3cf71a8a4173 f17f3712f2c4ab1b6 fed35a685447be3ea f5507b036fd84' +
    '5fae fcb06a31c450d17f6 fd0f35cb7e1f9c3a6 f6e5dd088ada9bcf4 fbd577c' +
    'eb1d02d50d fb7d0c581406f231c f6ab495cbf713c188 f37a3d64de8d80191 f' +
    '2bc2b68002b130b6 fcc55f71532885008 f5fc11fc857dd4cdb f1cb6d0983bc8' +
    '7025 f421c3533c6f9920b f996c36bb80cddc91 fe956e8428eedbc24 fb0f011' +
    '54c3bff0f7 fcdd16f9f0ce80005 ff59526b124044706 f1b413f3b7f6e4036 f' +
    '6a0c939790368009 fa3e266d3ea320eda f67281b77f3146f07 fb36ef2bb329b' +
    '5b8e f3956b0b55f336a84 fe1cace020ef621ad f8bf4bf773fba651d f91a6fd' +
    'e58e46d9d4 fb005117e3b7d69aa f2c5562ad24e76bc7 fd1632720d3046712|f' +
    '79724f881ce07cca',
    'prod|fd9d78a77d040ff9e f6350ae69d8fb425a fac3afe2ca1c854fd fb69f41' +
    '8ac5ad2ddf f79724f881ce07cca f6d9776546d138d74 f924516614df89bfc f' +
    '502e3cf71a8a4173 f17f3712f2c4ab1b6 fed35a685447be3ea f5507b036fd84' +
    '5fae fcb06a31c450d17f6 fd0f35cb7e1f9c3a6 f6e5dd088ada9bcf4 fbd577c' +
    'eb1d02d50d fb7d0c581406f231c f6ab495cbf713c188 f37a3d64de8d80191 f' +
    '2bc2b68002b130b6 fcc55f71532885008 f5fc11fc857dd4cdb f1cb6d0983bc8' +
    '7025 f421c3533c6f9920b f996c36bb80cddc91 fe956e8428eedbc24 fb0f011' +
    '54c3bff0f7 fcdd16f9f0ce80005 ff59526b124044706 f1b413f3b7f6e4036 f' +
    '6a0c939790368009 fa3e266d3ea320eda f67281b77f3146f07 fb36ef2bb329b' +
    '5b8e f3956b0b55f336a84 fe1cace020ef621ad f8bf4bf773fba651d f91a6fd' +
    'e58e46d9d4 fb005117e3b7d69aa f2c5562ad24e76bc7 fd1632720d3046712|f' +
    '7ff0000000000000',
    'dist|fd9d78a77d040ff9e f6350ae69d8fb425a fac3afe2ca1c854fd fb69f41' +
    '8ac5ad2ddf f79724f881ce07cca f6d9776546d138d74 f924516614df89bfc f' +
    '502e3cf71a8a4173 f17f3712f2c4ab1b6 fed35a685447be3ea f5507b036fd84' +
    '5fae fcb06a31c450d17f6 fd0f35cb7e1f9c3a6 f6e5dd088ada9bcf4 fbd577c' +
    'eb1d02d50d fb7d0c581406f231c f6ab495cbf713c188 f37a3d64de8d80191 f' +
    '2bc2b68002b130b6 fcc55f71532885008 f5fc11fc857dd4cdb f1cb6d0983bc8' +
    '7025 f421c3533c6f9920b f996c36bb80cddc91 fe956e8428eedbc24 fb0f011' +
    '54c3bff0f7 fcdd16f9f0ce80005 ff59526b124044706 f1b413f3b7f6e4036 f' +
    '6a0c939790368009 fa3e266d3ea320eda f67281b77f3146f07 fb36ef2bb329b' +
    '5b8e f3956b0b55f336a84 fe1cace020ef621ad f8bf4bf773fba651d f91a6fd' +
    'e58e46d9d4 fb005117e3b7d69aa f2c5562ad24e76bc7 fd1632720d3046712/f' +
    '3fb8c8d6344f139d fc03933259c0b6ef0 f411b904556efd688 f4104b4de7e3b' +
    'b488 f800000023b4eb5c5 fc043463dc5988b18 f4108be33dcd329c0 fbd9687' +
    'd1d01031f9 fc1110f4cd6506300 fc000d962f546ff50 f431e7a16cac559d5 f' +
    'c0316da7fa5d629e fbff854e81170e240 fe8f1dda9eb7b4459 fc04020bac1b5' +
    'e919 f3f784e804a2887f6 fc00a9436abdd3e20 f2a12686515ea2f86 fc02f73' +
    'ee410dcb5a f4040e2365f5f0a76 fd67377c5953315cc f403aef55537c7d1c f' +
    '403529de68f5ed3c fc043f98a982c123b f40101f51d4e33468 fc0429724140d' +
    'eea9 fc112b908f4b97086 fff25daa75fa8c2da f60c67e0b4758e254 fc02e6d' +
    'c9590b446c fc00565fcd6a324c0 f3b16e27a65f861b7 fb99d9b5545a7c0c5 f' +
    'f08763ca55dfcfe4 fc026cfc09a128a86 f5396d6b88bc84245 f41207467edb9' +
    'ad6c f403045b40af703c4 f3e8f605979cf65ba fbcff2dfbac1d6637|f7f25da' +
    'a75fa8c2da',
    'dist|fd9d78a77d040ff9e f6350ae69d8fb425a fac3afe2ca1c854fd fb69f41' +
    '8ac5ad2ddf f79724f881ce07cca f6d9776546d138d74 f924516614df89bfc f' +
    '502e3cf71a8a4173 f17f3712f2c4ab1b6 fed35a685447be3ea f5507b036fd84' +
    '5fae fcb06a31c450d17f6 fd0f35cb7e1f9c3a6 f6e5dd088ada9bcf4 fbd577c' +
    'eb1d02d50d fb7d0c581406f231c f6ab495cbf713c188 f37a3d64de8d80191 f' +
    '2bc2b68002b130b6 fcc55f71532885008 f5fc11fc857dd4cdb f1cb6d0983bc8' +
    '7025 f421c3533c6f9920b f996c36bb80cddc91 fe956e8428eedbc24 fb0f011' +
    '54c3bff0f7 fcdd16f9f0ce80005 ff59526b124044706 f1b413f3b7f6e4036 f' +
    '6a0c939790368009 fa3e266d3ea320eda f67281b77f3146f07 fb36ef2bb329b' +
    '5b8e f3956b0b55f336a84 fe1cace020ef621ad f8bf4bf773fba651d f91a6fd' +
    'e58e46d9d4 fb005117e3b7d69aa f2c5562ad24e76bc7 fd1632720d3046712/f' +
    '6350ae69d8fb425a fac3afe2ca1c854fd fb69f418ac5ad2ddf f79724f881ce0' +
    '7cca f6d9776546d138d74 f924516614df89bfc f502e3cf71a8a4173 f17f371' +
    '2f2c4ab1b6 fed35a685447be3ea f5507b036fd845fae fcb06a31c450d17f6 f' +
    'd0f35cb7e1f9c3a6 f6e5dd088ada9bcf4 fbd577ceb1d02d50d fb7d0c581406f' +
    '231c f6ab495cbf713c188 f37a3d64de8d80191 f2bc2b68002b130b6 fcc55f7' +
    '1532885008 f5fc11fc857dd4cdb f1cb6d0983bc87025 f421c3533c6f9920b f' +
    '996c36bb80cddc91 fe956e8428eedbc24 fb0f01154c3bff0f7 fcdd16f9f0ce8' +
    '0005 ff59526b124044706 f1b413f3b7f6e4036 f6a0c939790368009 fa3e266' +
    'd3ea320eda f67281b77f3146f07 fb36ef2bb329b5b8e f3956b0b55f336a84 f' +
    'e1cace020ef621ad f8bf4bf773fba651d f91a6fde58e46d9d4 fb005117e3b7d' +
    '69aa f2c5562ad24e76bc7 fd1632720d3046712 fd9d78a77d040ff9e|f7979e5' +
    '2bbf822d0e',
    'sumprod|fd9d78a77d040ff9e f6350ae69d8fb425a fac3afe2ca1c854fd fb69' +
    'f418ac5ad2ddf f79724f881ce07cca f6d9776546d138d74 f924516614df89bf' +
    'c f502e3cf71a8a4173 f17f3712f2c4ab1b6 fed35a685447be3ea f5507b036f' +
    'd845fae fcb06a31c450d17f6 fd0f35cb7e1f9c3a6 f6e5dd088ada9bcf4 fbd5' +
    '77ceb1d02d50d fb7d0c581406f231c f6ab495cbf713c188 f37a3d64de8d8019' +
    '1 f2bc2b68002b130b6 fcc55f71532885008 f5fc11fc857dd4cdb f1cb6d0983' +
    'bc87025 f421c3533c6f9920b f996c36bb80cddc91 fe956e8428eedbc24 fb0f' +
    '01154c3bff0f7 fcdd16f9f0ce80005 ff59526b124044706 f1b413f3b7f6e403' +
    '6 f6a0c939790368009 fa3e266d3ea320eda f67281b77f3146f07 fb36ef2bb3' +
    '29b5b8e f3956b0b55f336a84 fe1cace020ef621ad f8bf4bf773fba651d f91a' +
    '6fde58e46d9d4 fb005117e3b7d69aa f2c5562ad24e76bc7 fd1632720d304671' +
    '2/f3fb8c8d6344f139d fc03933259c0b6ef0 f411b904556efd688 f4104b4de7' +
    'e3bb488 f800000023b4eb5c5 fc043463dc5988b18 f4108be33dcd329c0 fbd9' +
    '687d1d01031f9 fc1110f4cd6506300 fc000d962f546ff50 f431e7a16cac559d' +
    '5 fc0316da7fa5d629e fbff854e81170e240 fe8f1dda9eb7b4459 fc04020bac' +
    '1b5e919 f3f784e804a2887f6 fc00a9436abdd3e20 f2a12686515ea2f86 fc02' +
    'f73ee410dcb5a f4040e2365f5f0a76 fd67377c5953315cc f403aef55537c7d1' +
    'c f403529de68f5ed3c fc043f98a982c123b f40101f51d4e33468 fc04297241' +
    '40deea9 fc112b908f4b97086 fff25daa75fa8c2da f60c67e0b4758e254 fc02' +
    'e6dc9590b446c fc00565fcd6a324c0 f3b16e27a65f861b7 fb99d9b5545a7c0c' +
    '5 ff08763ca55dfcfe4 fc026cfc09a128a86 f5396d6b88bc84245 f41207467e' +
    'db9ad6c f403045b40af703c4 f3e8f605979cf65ba fbcff2dfbac1d6637|nan',
    'sumprod|fd9d78a77d040ff9e f6350ae69d8fb425a fac3afe2ca1c854fd fb69' +
    'f418ac5ad2ddf f79724f881ce07cca f6d9776546d138d74 f924516614df89bf' +
    'c f502e3cf71a8a4173 f17f3712f2c4ab1b6 fed35a685447be3ea f5507b036f' +
    'd845fae fcb06a31c450d17f6 fd0f35cb7e1f9c3a6 f6e5dd088ada9bcf4 fbd5' +
    '77ceb1d02d50d fb7d0c581406f231c f6ab495cbf713c188 f37a3d64de8d8019' +
    '1 f2bc2b68002b130b6 fcc55f71532885008 f5fc11fc857dd4cdb f1cb6d0983' +
    'bc87025 f421c3533c6f9920b f996c36bb80cddc91 fe956e8428eedbc24 fb0f' +
    '01154c3bff0f7 fcdd16f9f0ce80005 ff59526b124044706 f1b413f3b7f6e403' +
    '6 f6a0c939790368009 fa3e266d3ea320eda f67281b77f3146f07 fb36ef2bb3' +
    '29b5b8e f3956b0b55f336a84 fe1cace020ef621ad f8bf4bf773fba651d f91a' +
    '6fde58e46d9d4 fb005117e3b7d69aa f2c5562ad24e76bc7 fd1632720d304671' +
    '2/fd1632720d3046712 f2c5562ad24e76bc7 fb005117e3b7d69aa f91a6fde58' +
    'e46d9d4 f8bf4bf773fba651d fe1cace020ef621ad f3956b0b55f336a84 fb36' +
    'ef2bb329b5b8e f67281b77f3146f07 fa3e266d3ea320eda f6a0c93979036800' +
    '9 f1b413f3b7f6e4036 ff59526b124044706 fcdd16f9f0ce80005 fb0f01154c' +
    '3bff0f7 fe956e8428eedbc24 f996c36bb80cddc91 f421c3533c6f9920b f1cb' +
    '6d0983bc87025 f5fc11fc857dd4cdb fcc55f71532885008 f2bc2b68002b130b' +
    '6 f37a3d64de8d80191 f6ab495cbf713c188 fb7d0c581406f231c fbd577ceb1' +
    'd02d50d f6e5dd088ada9bcf4 fd0f35cb7e1f9c3a6 fcb06a31c450d17f6 f550' +
    '7b036fd845fae fed35a685447be3ea f17f3712f2c4ab1b6 f502e3cf71a8a417' +
    '3 f924516614df89bfc f6d9776546d138d74 f79724f881ce07cca fb69f418ac' +
    '5ad2ddf fac3afe2ca1c854fd f6350ae69d8fb425a fd9d78a77d040ff9e|nan',
    'sumprod|fd9d78a77d040ff9e f6350ae69d8fb425a fac3afe2ca1c854fd fb69' +
    'f418ac5ad2ddf f79724f881ce07cca f6d9776546d138d74 f924516614df89bf' +
    'c f502e3cf71a8a4173 f17f3712f2c4ab1b6 fed35a685447be3ea f5507b036f' +
    'd845fae fcb06a31c450d17f6 fd0f35cb7e1f9c3a6 f6e5dd088ada9bcf4 fbd5' +
    '77ceb1d02d50d fb7d0c581406f231c f6ab495cbf713c188 f37a3d64de8d8019' +
    '1 f2bc2b68002b130b6 fcc55f71532885008 f5fc11fc857dd4cdb f1cb6d0983' +
    'bc87025 f421c3533c6f9920b f996c36bb80cddc91 fe956e8428eedbc24 fb0f' +
    '01154c3bff0f7 fcdd16f9f0ce80005 ff59526b124044706 f1b413f3b7f6e403' +
    '6 f6a0c939790368009 fa3e266d3ea320eda f67281b77f3146f07 fb36ef2bb3' +
    '29b5b8e f3956b0b55f336a84 fe1cace020ef621ad f8bf4bf773fba651d f91a' +
    '6fde58e46d9d4 fb005117e3b7d69aa f2c5562ad24e76bc7 fd1632720d304671' +
    '2/f59d78a77d040ff9e fe350ae69d8fb425a f2c3afe2ca1c854fd f369f418ac' +
    '5ad2ddf ff9724f881ce07cca fed9776546d138d74 f124516614df89bfc fd02' +
    'e3cf71a8a4173 f97f3712f2c4ab1b6 f6d35a685447be3ea fd507b036fd845fa' +
    'e f4b06a31c450d17f6 f50f35cb7e1f9c3a6 fee5dd088ada9bcf4 f3d577ceb1' +
    'd02d50d f37d0c581406f231c feab495cbf713c188 fb7a3d64de8d80191 fabc' +
    '2b68002b130b6 f4c55f71532885008 fdfc11fc857dd4cdb f9cb6d0983bc8702' +
    '5 fc21c3533c6f9920b f196c36bb80cddc91 f6956e8428eedbc24 f30f01154c' +
    '3bff0f7 f4dd16f9f0ce80005 f759526b124044706 f9b413f3b7f6e4036 fea0' +
    'c939790368009 f23e266d3ea320eda fe7281b77f3146f07 f336ef2bb329b5b8' +
    'e fb956b0b55f336a84 f61cace020ef621ad f0bf4bf773fba651d f11a6fde58' +
    'e46d9d4 f3005117e3b7d69aa fac5562ad24e76bc7 f51632720d3046712|ffff' +
    '0000000000000',
    'hypots|f45742b3a9f20b05c fc610f2b813e4f2a8 f63957b991af0a045 fc413' +
    '8424596a7f7c f34ceca4fd73dbb8e fcad0374195d291f6 f4c70387b1d70ef57' +
    ' f54d3c6043e4d4c25 f68464ec824471c08 f1941ea771bc7ad86 fedbbe9f605' +
    'eb74cf fe2343b24e993454e f830298787eeca4af fd2200d98abcfb00d f1e77' +
    '142a3c3d56b2 f1e854be9dfe5c2b1 f6705c60fe8d2667a f2945121fb436f8c8' +
    ' f74e3d9d7db990ec4 f3d1f97ec294490c0 ffd0543ec0223473a f0d319b887f' +
    '073832 f6eb5ff5ef03ba54d f889a4d827c11ca92 f56d1797ea7122c76 ffa22' +
    'a9cf0604bdcc ff4c719de9519f211 f99d6486636c046fb f40ac65e1a82af6e6' +
    ' f809f31d6ce076e7e f7e232573b21b4741 f489673de4745938d f0d16725e75' +
    '374f91 f8f7091854432b974 fa2250263d1189a16 fac5d5a3f48e96da1 f1702' +
    'c67038e6f12e f71cef2db606b922d fec582f1c9059b1e4 fc1d09092ed99691c' +
    '|f7e232573b21c0434',
    'fsum|f45742b3a9f20b05c fc610f2b813e4f2a8 f63957b991af0a045 fc41384' +
    '24596a7f7c f34ceca4fd73dbb8e fcad0374195d291f6 f4c70387b1d70ef57 f' +
    '54d3c6043e4d4c25 f68464ec824471c08 f1941ea771bc7ad86 fedbbe9f605eb' +
    '74cf fe2343b24e993454e f830298787eeca4af fd2200d98abcfb00d f1e7714' +
    '2a3c3d56b2 f1e854be9dfe5c2b1 f6705c60fe8d2667a f2945121fb436f8c8 f' +
    '74e3d9d7db990ec4 f3d1f97ec294490c0 ffd0543ec0223473a f0d319b887f07' +
    '3832 f6eb5ff5ef03ba54d f889a4d827c11ca92 f56d1797ea7122c76 ffa22a9' +
    'cf0604bdcc ff4c719de9519f211 f99d6486636c046fb f40ac65e1a82af6e6 f' +
    '809f31d6ce076e7e f7e232573b21b4741 f489673de4745938d f0d16725e7537' +
    '4f91 f8f7091854432b974 fa2250263d1189a16 fac5d5a3f48e96da1 f1702c6' +
    '7038e6f12e f71cef2db606b922d fec582f1c9059b1e4 fc1d09092ed99691c|f' +
    '7e23256e612046b8',
    'prod|f45742b3a9f20b05c fc610f2b813e4f2a8 f63957b991af0a045 fc41384' +
    '24596a7f7c f34ceca4fd73dbb8e fcad0374195d291f6 f4c70387b1d70ef57 f' +
    '54d3c6043e4d4c25 f68464ec824471c08 f1941ea771bc7ad86 fedbbe9f605eb' +
    '74cf fe2343b24e993454e f830298787eeca4af fd2200d98abcfb00d f1e7714' +
    '2a3c3d56b2 f1e854be9dfe5c2b1 f6705c60fe8d2667a f2945121fb436f8c8 f' +
    '74e3d9d7db990ec4 f3d1f97ec294490c0 ffd0543ec0223473a f0d319b887f07' +
    '3832 f6eb5ff5ef03ba54d f889a4d827c11ca92 f56d1797ea7122c76 ffa22a9' +
    'cf0604bdcc ff4c719de9519f211 f99d6486636c046fb f40ac65e1a82af6e6 f' +
    '809f31d6ce076e7e f7e232573b21b4741 f489673de4745938d f0d16725e7537' +
    '4f91 f8f7091854432b974 fa2250263d1189a16 fac5d5a3f48e96da1 f1702c6' +
    '7038e6f12e f71cef2db606b922d fec582f1c9059b1e4 fc1d09092ed99691c|f' +
    '7ff0000000000000',
    'dist|f45742b3a9f20b05c fc610f2b813e4f2a8 f63957b991af0a045 fc41384' +
    '24596a7f7c f34ceca4fd73dbb8e fcad0374195d291f6 f4c70387b1d70ef57 f' +
    '54d3c6043e4d4c25 f68464ec824471c08 f1941ea771bc7ad86 fedbbe9f605eb' +
    '74cf fe2343b24e993454e f830298787eeca4af fd2200d98abcfb00d f1e7714' +
    '2a3c3d56b2 f1e854be9dfe5c2b1 f6705c60fe8d2667a f2945121fb436f8c8 f' +
    '74e3d9d7db990ec4 f3d1f97ec294490c0 ffd0543ec0223473a f0d319b887f07' +
    '3832 f6eb5ff5ef03ba54d f889a4d827c11ca92 f56d1797ea7122c76 ffa22a9' +
    'cf0604bdcc ff4c719de9519f211 f99d6486636c046fb f40ac65e1a82af6e6 f' +
    '809f31d6ce076e7e f7e232573b21b4741 f489673de4745938d f0d16725e7537' +
    '4f91 f8f7091854432b974 fa2250263d1189a16 fac5d5a3f48e96da1 f1702c6' +
    '7038e6f12e f71cef2db606b922d fec582f1c9059b1e4 fc1d09092ed99691c/f' +
    'c125e93f58fc3984 f4123685f9bef8738 f39e74b4f64b3f2c6 fbffb00030110' +
    'c3a0 fc0415b95f787b994 f2e9a2b4d51ffa5dc f4116e748a1fa3e54 f412968' +
    'e40a5c1ae4 f32a7b7b5e5d7e588 f4036225c31117c6e f412076c8eb7dede4 f' +
    'c0e2421965df0420 f4d5b46d42843940c fc106373d0db57628 f3e7755aaa72a' +
    '1c20 fee05417a5fd59a50 f403a34a698a46e10 f403d730bdf3628b8 fc12b0a' +
    'dff5b76496 fc12cc67d99ac357a fbdea347dfac4e248 f4120410b490e4054 f' +
    'ba21d6c2b39577e6 f4025601fac0793b0 fd5f1191c637f52c2 f403414bad278' +
    '5196 f403fedc26c09e038 fbf6900ea1b1edb57 fc042402c0f6a4567 f4039ee' +
    '2ffa4d99c0 f4042c545914e8484 f4026c37eef086d84 f3fcbcf507e9ae200 f' +
    'c127559905407cf8 f402f5edb15510df0 fc00de0e987f38d60 fc02d6de0d4a4' +
    '41a8 f68646f2281b9a710 fba7378beac1c6e24 f40ed211868d1c5e0|f7e2325' +
    '73b21c0434',
    'dist|f45742b3a9f20b05c fc610f2b813e4f2a8 f63957b991af0a045 fc41384' +
    '24596a7f7c f34ceca4fd73dbb8e fcad0374195d291f6 f4c70387b1d70ef57 f' +
    '54d3c6043e4d4c25 f68464ec824471c08 f1941ea771bc7ad86 fedbbe9f605eb' +
    '74cf fe2343b24e993454e f830298787eeca4af fd2200d98abcfb00d f1e7714' +
    '2a3c3d56b2 f1e854be9dfe5c2b1 f6705c60fe8d2667a f2945121fb436f8c8 f' +
    '74e3d9d7db990ec4 f3d1f97ec294490c0 ffd0543ec0223473a f0d319b887f07' +
    '3832 f6eb5ff5ef03ba54d f889a4d827c11ca92 f56d1797ea7122c76 ffa22a9' +
    'cf0604bdcc ff4c719de9519f211 f99d6486636c046fb f40ac65e1a82af6e6 f' +
    '809f31d6ce076e7e f7e232573b21b4741 f489673de4745938d f0d16725e7537' +
    '4f91 f8f7091854432b974 fa2250263d1189a16 fac5d5a3f48e96da1 f1702c6' +
    '7038e6f12e f71cef2db606b922d fec582f1c9059b1e4 fc1d09092ed99691c/f' +
    'c610f2b813e4f2a8 f63957b991af0a045 fc4138424596a7f7c f34ceca4fd73d' +
    'bb8e fcad0374195d291f6 f4c70387b1d70ef57 f54d3c6043e4d4c25 f68464e' +
    'c824471c08 f1941ea771bc7ad86 fedbbe9f605eb74cf fe2343b24e993454e f' +
    '830298787eeca4af fd2200d98abcfb00d f1e77142a3c3d56b2 f1e854be9dfe5' +
    'c2b1 f6705c60fe8d2667a f2945121fb436f8c8 f74e3d9d7db990ec4 f3d1f97' +
    'ec294490c0 ffd0543ec0223473a f0d319b887f073832 f6eb5ff5ef03ba54d f' +
    '889a4d827c11ca92 f56d1797ea7122c76 ffa22a9cf0604bdcc ff4c719de9519' +
    'f211 f99d6486636c046fb f40ac65e1a82af6e6 f809f31d6ce076e7e f7e2325' +
    '73b21b4741 f489673de4745938d f0d16725e75374f91 f8f7091854432b974 f' +
    'a2250263d1189a16 fac5d5a3f48e96da1 f1702c67038e6f12e f71cef2db606b' +
    '922d fec582f1c9059b1e4 fc1d09092ed99691c f45742b3a9f20b05c|f7e2b13' +
    'b326591f2b',
    'sumprod|f45742b3a9f20b05c fc610f2b813e4f2a8 f63957b991af0a045 fc41' +
    '38424596a7f7c f34ceca4fd73dbb8e fcad0374195d291f6 f4c70387b1d70ef5' +
    '7 f54d3c6043e4d4c25 f68464ec824471c08 f1941ea771bc7ad86 fedbbe9f60' +
    '5eb74cf fe2343b24e993454e f830298787eeca4af fd2200d98abcfb00d f1e7' +
    '7142a3c3d56b2 f1e854be9dfe5c2b1 f6705c60fe8d2667a f2945121fb436f8c' +
    '8 f74e3d9d7db990ec4 f3d1f97ec294490c0 ffd0543ec0223473a f0d319b887' +
    'f073832 f6eb5ff5ef03ba54d f889a4d827c11ca92 f56d1797ea7122c76 ffa2' +
    '2a9cf0604bdcc ff4c719de9519f211 f99d6486636c046fb f40ac65e1a82af6e' +
    '6 f809f31d6ce076e7e f7e232573b21b4741 f489673de4745938d f0d16725e7' +
    '5374f91 f8f7091854432b974 fa2250263d1189a16 fac5d5a3f48e96da1 f170' +
    '2c67038e6f12e f71cef2db606b922d fec582f1c9059b1e4 fc1d09092ed99691' +
    'c/fc125e93f58fc3984 f4123685f9bef8738 f39e74b4f64b3f2c6 fbffb00030' +
    '110c3a0 fc0415b95f787b994 f2e9a2b4d51ffa5dc f4116e748a1fa3e54 f412' +
    '968e40a5c1ae4 f32a7b7b5e5d7e588 f4036225c31117c6e f412076c8eb7dede' +
    '4 fc0e2421965df0420 f4d5b46d42843940c fc106373d0db57628 f3e7755aaa' +
    '72a1c20 fee05417a5fd59a50 f403a34a698a46e10 f403d730bdf3628b8 fc12' +
    'b0adff5b76496 fc12cc67d99ac357a fbdea347dfac4e248 f4120410b490e405' +
    '4 fba21d6c2b39577e6 f4025601fac0793b0 fd5f1191c637f52c2 f403414bad' +
    '2785196 f403fedc26c09e038 fbf6900ea1b1edb57 fc042402c0f6a4567 f403' +
    '9ee2ffa4d99c0 f4042c545914e8484 f4026c37eef086d84 f3fcbcf507e9ae20' +
    '0 fc127559905407cf8 f402f5edb15510df0 fc00de0e987f38d60 fc02d6de0d' +
    '4a441a8 f68646f2281b9a710 fba7378beac1c6e24 f40ed211868d1c5e0|f7ff' +
    '0000000000000',
    'sumprod|f45742b3a9f20b05c fc610f2b813e4f2a8 f63957b991af0a045 fc41' +
    '38424596a7f7c f34ceca4fd73dbb8e fcad0374195d291f6 f4c70387b1d70ef5' +
    '7 f54d3c6043e4d4c25 f68464ec824471c08 f1941ea771bc7ad86 fedbbe9f60' +
    '5eb74cf fe2343b24e993454e f830298787eeca4af fd2200d98abcfb00d f1e7' +
    '7142a3c3d56b2 f1e854be9dfe5c2b1 f6705c60fe8d2667a f2945121fb436f8c' +
    '8 f74e3d9d7db990ec4 f3d1f97ec294490c0 ffd0543ec0223473a f0d319b887' +
    'f073832 f6eb5ff5ef03ba54d f889a4d827c11ca92 f56d1797ea7122c76 ffa2' +
    '2a9cf0604bdcc ff4c719de9519f211 f99d6486636c046fb f40ac65e1a82af6e' +
    '6 f809f31d6ce076e7e f7e232573b21b4741 f489673de4745938d f0d16725e7' +
    '5374f91 f8f7091854432b974 fa2250263d1189a16 fac5d5a3f48e96da1 f170' +
    '2c67038e6f12e f71cef2db606b922d fec582f1c9059b1e4 fc1d09092ed99691' +
    'c/fc1d09092ed99691c fec582f1c9059b1e4 f71cef2db606b922d f1702c6703' +
    '8e6f12e fac5d5a3f48e96da1 fa2250263d1189a16 f8f7091854432b974 f0d1' +
    '6725e75374f91 f489673de4745938d f7e232573b21b4741 f809f31d6ce076e7' +
    'e f40ac65e1a82af6e6 f99d6486636c046fb ff4c719de9519f211 ffa22a9cf0' +
    '604bdcc f56d1797ea7122c76 f889a4d827c11ca92 f6eb5ff5ef03ba54d f0d3' +
    '19b887f073832 ffd0543ec0223473a f3d1f97ec294490c0 f74e3d9d7db990ec' +
    '4 f2945121fb436f8c8 f6705c60fe8d2667a f1e854be9dfe5c2b1 f1e77142a3' +
    'c3d56b2 fd2200d98abcfb00d f830298787eeca4af fe2343b24e993454e fedb' +
    'be9f605eb74cf f1941ea771bc7ad86 f68464ec824471c08 f54d3c6043e4d4c2' +
    '5 f4c70387b1d70ef57 fcad0374195d291f6 f34ceca4fd73dbb8e fc41384245' +
    '96a7f7c f63957b991af0a045 fc610f2b813e4f2a8 f45742b3a9f20b05c|f7ff' +
    '0000000000000',
    'sumprod|f45742b3a9f20b05c fc610f2b813e4f2a8 f63957b991af0a045 fc41' +
    '38424596a7f7c f34ceca4fd73dbb8e fcad0374195d291f6 f4c70387b1d70ef5' +
    '7 f54d3c6043e4d4c25 f68464ec824471c08 f1941ea771bc7ad86 fedbbe9f60' +
    '5eb74cf fe2343b24e993454e f830298787eeca4af fd2200d98abcfb00d f1e7' +
    '7142a3c3d56b2 f1e854be9dfe5c2b1 f6705c60fe8d2667a f2945121fb436f8c' +
    '8 f74e3d9d7db990ec4 f3d1f97ec294490c0 ffd0543ec0223473a f0d319b887' +
    'f073832 f6eb5ff5ef03ba54d f889a4d827c11ca92 f56d1797ea7122c76 ffa2' +
    '2a9cf0604bdcc ff4c719de9519f211 f99d6486636c046fb f40ac65e1a82af6e' +
    '6 f809f31d6ce076e7e f7e232573b21b4741 f489673de4745938d f0d16725e7' +
    '5374f91 f8f7091854432b974 fa2250263d1189a16 fac5d5a3f48e96da1 f170' +
    '2c67038e6f12e f71cef2db606b922d fec582f1c9059b1e4 fc1d09092ed99691' +
    'c/fc5742b3a9f20b05c f4610f2b813e4f2a8 fe3957b991af0a045 f441384245' +
    '96a7f7c fb4ceca4fd73dbb8e f4ad0374195d291f6 fcc70387b1d70ef57 fd4d' +
    '3c6043e4d4c25 fe8464ec824471c08 f9941ea771bc7ad86 f6dbbe9f605eb74c' +
    'f f62343b24e993454e f030298787eeca4af f52200d98abcfb00d f9e77142a3' +
    'c3d56b2 f9e854be9dfe5c2b1 fe705c60fe8d2667a fa945121fb436f8c8 ff4e' +
    '3d9d7db990ec4 fbd1f97ec294490c0 f7d0543ec0223473a f8d319b887f07383' +
    '2 feeb5ff5ef03ba54d f089a4d827c11ca92 fd6d1797ea7122c76 f7a22a9cf0' +
    '604bdcc f74c719de9519f211 f19d6486636c046fb fc0ac65e1a82af6e6 f009' +
    'f31d6ce076e7e ffe232573b21b4741 fc89673de4745938d f8d16725e75374f9' +
    '1 f0f7091854432b974 f22250263d1189a16 f2c5d5a3f48e96da1 f9702c6703' +
    '8e6f12e ff1cef2db606b922d f6c582f1c9059b1e4 f41d09092ed99691c|ffff' +
    '0000000000000',
    'hypots|f07a69ccf55993dc4 ff473c940da55f61a fc8a547cf7e98044c fea07' +
    '2fa1b2025068 f039e7680180aabd6 fef11075e4b6490c7 f628c341271984849' +
    ' f49930fccd0dd5ab2 f95f4633f6b21128f f4dc7e6976713a9d8 febb52e9391' +
    'a9abca f50d0bdbb4c07edfc fcfd178b563412ec4 f81b19db080ae94cc f3198' +
    '963c4efc0d17 f64174f08c6a84b9f fec244f298fdff0ad fac210c8aa651e1ca' +
    ' f364e738063950a00 f936d691a4df28620 f5fd58134211d1040 f3d571d836a' +
    'd2f6bc f32d33da9f6076d19 fe6319f333faa8a54 f30c6b978bee29d8b fd9d3' +
    'ef4ac3b73402 fbdd18b40f5cbaf16 fc46770ffcea31a42 f7e332f919c513840' +
    ' fcaba89344af6af28 f4197f7a0d29f9f71 f6e810bac33e367f7 f7e57b8668a' +
    '83315b f71deca65a4980164 fb3039b49f6a4185a f1ee1f1ba297966ce fb411' +
    '22544e4cde63 f399ff607e9cccb86 f32183b436e266b34 f98ed6567f2a64bc6' +
    '|f7e58334d5443d3d4',
    'fsum|f07a69ccf55993dc4 ff473c940da55f61a fc8a547cf7e98044c fea072f' +
    'a1b2025068 f039e7680180aabd6 fef11075e4b6490c7 f628c341271984849 f' +
    '49930fccd0dd5ab2 f95f4633f6b21128f f4dc7e6976713a9d8 febb52e9391a9' +
    'abca f50d0bdbb4c07edfc fcfd178b563412ec4 f81b19db080ae94cc f319896' +
    '3c4efc0d17 f64174f08c6a84b9f fec244f298fdff0ad fac210c8aa651e1ca f' +
    '364e738063950a00 f936d691a4df28620 f5fd58134211d1040 f3d571d836ad2' +
    'f6bc f32d33da9f6076d19 fe6319f333faa8a54 f30c6b978bee29d8b fd9d3ef' +
    '4ac3b73402 fbdd18b40f5cbaf16 fc46770ffcea31a42 f7e332f919c513840 f' +
    'caba89344af6af28 f4197f7a0d29f9f71 f6e810bac33e367f7 f7e57b8668a83' +
    '315b f71deca65a4980164 fb3039b49f6a4185a f1ee1f1ba297966ce fb41122' +
    '544e4cde63 f399ff607e9cccb86 f32183b436e266b34 f98ed6567f2a64bc6|f' +
    '7e5c844af1977f6b',
    'prod|f07a69ccf55993dc4 ff473c940da55f61a fc8a547cf7e98044c fea072f' +
    'a1b2025068 f039e7680180aabd6 fef11075e4b6490c7 f628c341271984849 f' +
    '49930fccd0dd5ab2 f95f4633f6b21128f f4dc7e6976713a9d8 febb52e9391a9' +
    'abca f50d0bdbb4c07edfc fcfd178b563412ec4 f81b19db080ae94cc f319896' +
    '3c4efc0d17 f64174f08c6a84b9f fec244f298fdff0ad fac210c8aa651e1ca f' +
    '364e738063950a00 f936d691a4df28620 f5fd58134211d1040 f3d571d836ad2' +
    'f6bc f32d33da9f6076d19 fe6319f333faa8a54 f30c6b978bee29d8b fd9d3ef' +
    '4ac3b73402 fbdd18b40f5cbaf16 fc46770ffcea31a42 f7e332f919c513840 f' +
    'caba89344af6af28 f4197f7a0d29f9f71 f6e810bac33e367f7 f7e57b8668a83' +
    '315b f71deca65a4980164 fb3039b49f6a4185a f1ee1f1ba297966ce fb41122' +
    '544e4cde63 f399ff607e9cccb86 f32183b436e266b34 f98ed6567f2a64bc6|f' +
    'fff0000000000000',
    'dist|f07a69ccf55993dc4 ff473c940da55f61a fc8a547cf7e98044c fea072f' +
    'a1b2025068 f039e7680180aabd6 fef11075e4b6490c7 f628c341271984849 f' +
    '49930fccd0dd5ab2 f95f4633f6b21128f f4dc7e6976713a9d8 febb52e9391a9' +
    'abca f50d0bdbb4c07edfc fcfd178b563412ec4 f81b19db080ae94cc f319896' +
    '3c4efc0d17 f64174f08c6a84b9f fec244f298fdff0ad fac210c8aa651e1ca f' +
    '364e738063950a00 f936d691a4df28620 f5fd58134211d1040 f3d571d836ad2' +
    'f6bc f32d33da9f6076d19 fe6319f333faa8a54 f30c6b978bee29d8b fd9d3ef' +
    '4ac3b73402 fbdd18b40f5cbaf16 fc46770ffcea31a42 f7e332f919c513840 f' +
    'caba89344af6af28 f4197f7a0d29f9f71 f6e810bac33e367f7 f7e57b8668a83' +
    '315b f71deca65a4980164 fb3039b49f6a4185a f1ee1f1ba297966ce fb41122' +
    '544e4cde63 f399ff607e9cccb86 f32183b436e266b34 f98ed6567f2a64bc6/f' +
    '401853029312a948 fc12a2eb120441aa6 fbfd7e3ba70264400 f127f4d1f9d88' +
    'da14 f36a4e3dc8aae21f3 fbfdd9f18ae218100 fa855c066bb3d0cd4 f3e0de5' +
    '466cd3d854 fc02e65a7c53bd7c8 f058b265d6ade3a2f fbd6fdb3ebba84e1f f' +
    'ea422261e22e831d f3fb43389fbecc564 fc00f449ab3187920 fba42a08c6ea3' +
    '0cd6 f3b6d48db492ea7a5 fc12445a53a0f12bd fc10688a1a946f270 fc01351' +
    '059e3c37d0 f403d8db7cac2af2c fba52bee5aae0626b fc02f3bc7cd01a320 f' +
    '38f2b1e8cf11e766 f3cf1c3d7cca6b4c6 fc0d88c8ca6099540 fc0288e354267' +
    'cc54 fc029d0242094deb4 f4032dcbb417b2ee0 fd4b7ad218643b33e fc12044' +
    '278c24d7c5 fc021ccf0110b4e98 f4035d2c01d7c5298 f411ddec0ca1f28fc f' +
    'bfcf0d368a5c0c00 fc12431cac1aca8ec fc040e7891665b561 f40195622748c' +
    'ad58 fc12c28156dbff8cd fc04190a321001323 fbed77a6027bee6bb|f7e5833' +
    '4d5443d3d4',
    'dist|f07a69ccf55993dc4 ff473c940da55f61a fc8a547cf7e98044c fea072f' +
    'a1b2025068 f039e7680180aabd6 fef11075e4b6490c7 f628c341271984849 f' +
    '49930fccd0dd5ab2 f95f4633f6b21128f f4dc7e6976713a9d8 febb52e9391a9' +
    'abca f50d0bdbb4c07edfc fcfd178b563412ec4 f81b19db080ae94cc f319896' +
    '3c4efc0d17 f64174f08c6a84b9f fec244f298fdff0ad fac210c8aa651e1ca f' +
    '364e738063950a00 f936d691a4df28620 f5fd58134211d1040 f3d571d836ad2' +
    'f6bc f32d33da9f6076d19 fe6319f333faa8a54 f30c6b978bee29d8b fd9d3ef' +
    '4ac3b73402 fbdd18b40f5cbaf16 fc46770ffcea31a42 f7e332f919c513840 f' +
    'caba89344af6af28 f4197f7a0d29f9f71 f6e810bac33e367f7 f7e57b8668a83' +
    '315b f71deca65a4980164 fb3039b49f6a4185a f1ee1f1ba297966ce fb41122' +
    '544e4cde63 f399ff607e9cccb86 f32183b436e266b34 f98ed6567f2a64bc6/f' +
    'f473c940da55f61a fc8a547cf7e98044c fea072fa1b2025068 f039e7680180a' +
    'abd6 fef11075e4b6490c7 f628c341271984849 f49930fccd0dd5ab2 f95f463' +
    '3f6b21128f f4dc7e6976713a9d8 febb52e9391a9abca f50d0bdbb4c07edfc f' +
    'cfd178b563412ec4 f81b19db080ae94cc f3198963c4efc0d17 f64174f08c6a8' +
    '4b9f fec244f298fdff0ad fac210c8aa651e1ca f364e738063950a00 f936d69' +
    '1a4df28620 f5fd58134211d1040 f3d571d836ad2f6bc f32d33da9f6076d19 f' +
    'e6319f333faa8a54 f30c6b978bee29d8b fd9d3ef4ac3b73402 fbdd18b40f5cb' +
    'af16 fc46770ffcea31a42 f7e332f919c513840 fcaba89344af6af28 f4197f7' +
    'a0d29f9f71 f6e810bac33e367f7 f7e57b8668a83315b f71deca65a4980164 f' +
    'b3039b49f6a4185a f1ee1f1ba297966ce fb41122544e4cde63 f399ff607e9cc' +
    'cb86 f32183b436e266b34 f98ed6567f2a64bc6 f07a69ccf55993dc4|f7e611c' +
    'bd77658425',
    'sumprod|f07a69ccf55993dc4 ff473c940da55f61a fc8a547cf7e98044c fea0' +
    '72fa1b2025068 f039e7680180aabd6 fef11075e4b6490c7 f628c34127198484' +
    '9 f49930fccd0dd5ab2 f95f4633f6b21128f f4dc7e6976713a9d8 febb52e939' +
    '1a9abca f50d0bdbb4c07edfc fcfd178b563412ec4 f81b19db080ae94cc f319' +
    '8963c4efc0d17 f64174f08c6a84b9f fec244f298fdff0ad fac210c8aa651e1c' +
    'a f364e738063950a00 f936d691a4df28620 f5fd58134211d1040 f3d571d836' +
    'ad2f6bc f32d33da9f6076d19 fe6319f333faa8a54 f30c6b978bee29d8b fd9d' +
    '3ef4ac3b73402 fbdd18b40f5cbaf16 fc46770ffcea31a42 f7e332f919c51384' +
    '0 fcaba89344af6af28 f4197f7a0d29f9f71 f6e810bac33e367f7 f7e57b8668' +
    'a83315b f71deca65a4980164 fb3039b49f6a4185a f1ee1f1ba297966ce fb41' +
    '122544e4cde63 f399ff607e9cccb86 f32183b436e266b34 f98ed6567f2a64bc' +
    '6/f401853029312a948 fc12a2eb120441aa6 fbfd7e3ba70264400 f127f4d1f9' +
    'd88da14 f36a4e3dc8aae21f3 fbfdd9f18ae218100 fa855c066bb3d0cd4 f3e0' +
    'de5466cd3d854 fc02e65a7c53bd7c8 f058b265d6ade3a2f fbd6fdb3ebba84e1' +
    'f fea422261e22e831d f3fb43389fbecc564 fc00f449ab3187920 fba42a08c6' +
    'ea30cd6 f3b6d48db492ea7a5 fc12445a53a0f12bd fc10688a1a946f270 fc01' +
    '351059e3c37d0 f403d8db7cac2af2c fba52bee5aae0626b fc02f3bc7cd01a32' +
    '0 f38f2b1e8cf11e766 f3cf1c3d7cca6b4c6 fc0d88c8ca6099540 fc0288e354' +
    '267cc54 fc029d0242094deb4 f4032dcbb417b2ee0 fd4b7ad218643b33e fc12' +
    '044278c24d7c5 fc021ccf0110b4e98 f4035d2c01d7c5298 f411ddec0ca1f28f' +
    'c fbfcf0d368a5c0c00 fc12431cac1aca8ec fc040e7891665b561 f401956227' +
    '48cad58 fc12c28156dbff8cd fc04190a321001323 fbed77a6027bee6bb|ffff' +
    '0000000000000',
    'sumprod|f07a69ccf55993dc4 ff473c940da55f61a fc8a547cf7e98044c fea0' +
    '72fa1b2025068 f039e7680180aabd6 fef11075e4b6490c7 f628c34127198484' +
    '9 f49930fccd0dd5ab2 f95f4633f6b21128f f4dc7e6976713a9d8 febb52e939' +
    '1a9abca f50d0bdbb4c07edfc fcfd178b563412ec4 f81b19db080ae94cc f319' +
    '8963c4efc0d17 f64174f08c6a84b9f fec244f298fdff0ad fac210c8aa651e1c' +
    'a f364e738063950a00 f936d691a4df28620 f5fd58134211d1040 f3d571d836' +
    'ad2f6bc f32d33da9f6076d19 fe6319f333faa8a54 f30c6b978bee29d8b fd9d' +
    '3ef4ac3b73402 fbdd18b40f5cbaf16 fc46770ffcea31a42 f7e332f919c51384' +
    '0 fcaba89344af6af28 f4197f7a0d29f9f71 f6e810bac33e367f7 f7e57b8668' +
    'a83315b f71deca65a4980164 fb3039b49f6a4185a f1ee1f1ba297966ce fb41' +
    '122544e4cde63 f399ff607e9cccb86 f32183b436e266b34 f98ed6567f2a64bc' +
    '6/f98ed6567f2a64bc6 f32183b436e266b34 f399ff607e9cccb86 fb41122544' +
    'e4cde63 f1ee1f1ba297966ce fb3039b49f6a4185a f71deca65a4980164 f7e5' +
    '7b8668a83315b f6e810bac33e367f7 f4197f7a0d29f9f71 fcaba89344af6af2' +
    '8 f7e332f919c513840 fc46770ffcea31a42 fbdd18b40f5cbaf16 fd9d3ef4ac' +
    '3b73402 f30c6b978bee29d8b fe6319f333faa8a54 f32d33da9f6076d19 f3d5' +
    '71d836ad2f6bc f5fd58134211d1040 f936d691a4df28620 f364e738063950a0' +
    '0 fac210c8aa651e1ca fec244f298fdff0ad f64174f08c6a84b9f f3198963c4' +
    'efc0d17 f81b19db080ae94cc fcfd178b563412ec4 f50d0bdbb4c07edfc febb' +
    '52e9391a9abca f4dc7e6976713a9d8 f95f4633f6b21128f f49930fccd0dd5ab' +
    '2 f628c341271984849 fef11075e4b6490c7 f039e7680180aabd6 fea072fa1b' +
    '2025068 fc8a547cf7e98044c ff473c940da55f61a f07a69ccf55993dc4|f7ff' +
    '0000000000000',
    'sumprod|f07a69ccf55993dc4 ff473c940da55f61a fc8a547cf7e98044c fea0' +
    '72fa1b2025068 f039e7680180aabd6 fef11075e4b6490c7 f628c34127198484' +
    '9 f49930fccd0dd5ab2 f95f4633f6b21128f f4dc7e6976713a9d8 febb52e939' +
    '1a9abca f50d0bdbb4c07edfc fcfd178b563412ec4 f81b19db080ae94cc f319' +
    '8963c4efc0d17 f64174f08c6a84b9f fec244f298fdff0ad fac210c8aa651e1c' +
    'a f364e738063950a00 f936d691a4df28620 f5fd58134211d1040 f3d571d836' +
    'ad2f6bc f32d33da9f6076d19 fe6319f333faa8a54 f30c6b978bee29d8b fd9d' +
    '3ef4ac3b73402 fbdd18b40f5cbaf16 fc46770ffcea31a42 f7e332f919c51384' +
    '0 fcaba89344af6af28 f4197f7a0d29f9f71 f6e810bac33e367f7 f7e57b8668' +
    'a83315b f71deca65a4980164 fb3039b49f6a4185a f1ee1f1ba297966ce fb41' +
    '122544e4cde63 f399ff607e9cccb86 f32183b436e266b34 f98ed6567f2a64bc' +
    '6/f87a69ccf55993dc4 f7473c940da55f61a f48a547cf7e98044c f6a072fa1b' +
    '2025068 f839e7680180aabd6 f6f11075e4b6490c7 fe28c341271984849 fc99' +
    '30fccd0dd5ab2 f15f4633f6b21128f fcdc7e6976713a9d8 f6bb52e9391a9abc' +
    'a fd0d0bdbb4c07edfc f4fd178b563412ec4 f01b19db080ae94cc fb198963c4' +
    'efc0d17 fe4174f08c6a84b9f f6c244f298fdff0ad f2c210c8aa651e1ca fb64' +
    'e738063950a00 f136d691a4df28620 fdfd58134211d1040 fbd571d836ad2f6b' +
    'c fb2d33da9f6076d19 f66319f333faa8a54 fb0c6b978bee29d8b f59d3ef4ac' +
    '3b73402 f3dd18b40f5cbaf16 f446770ffcea31a42 ffe332f919c513840 f4ab' +
    'a89344af6af28 fc197f7a0d29f9f71 fee810bac33e367f7 ffe57b8668a83315' +
    'b ff1deca65a4980164 f33039b49f6a4185a f9ee1f1ba297966ce f341122544' +
    'e4cde63 fb99ff607e9cccb86 fb2183b436e266b34 f18ed6567f2a64bc6|ffff' +
    '0000000000000',
    'hypots|fb9a1f0bca9842616 fbf009d48216419c4 fbb11177d47cd30ce fbb4d' +
    '5906fbe39456 f3c2fd4ff32765052 fbd43c7c22314426d fbef1bce704ca83a9' +
    ' f3dc02b0db98df83c fbb64a1c1a768d1f6 f3c9926df591c4898 fbbbff0e4fb' +
    'd1e500 fbdc6fd6f8b116074 f3d69ca99643cf532 fbdc6ff1c2803b202 f3f9d' +
    '3f64abb5974d fb9a2d8a721d38a2f fb9c901f56ceca7cd f39e80228d80e9c7e' +
    ' f3c949c043a3b907d fb96d9248ebf65717 fbad272616afba482 f3dcac395b6' +
    '5abd5f f3ce919650c187ba5 f3f11ee80c6ff30b1 fbb8d4eef52699929 fbe2f' +
    '60dda99630ef f3c62181088c6e97a f3da5e36789be46aa fbf4a95beb2223919' +
    ' fbe0fc822d621722c fbdcb39609b535fe0 f3a42675781d3bef1 fba6020ab85' +
    'c7a517 fbf89bfa582f8464d fb9fd830f4414e4bd fbd791ac0f4ae0952 f3c36' +
    '71bc6af8b167 fba1c27325c618905 fbaa23254df8046ee f3e4e52307b2f09b0' +
    '|f3f9ff777da6e022f',
    'fsum|fb9a1f0bca9842616 fbf009d48216419c4 fbb11177d47cd30ce fbb4d59' +
    '06fbe39456 f3c2fd4ff32765052 fbd43c7c22314426d fbef1bce704ca83a9 f' +
    '3dc02b0db98df83c fbb64a1c1a768d1f6 f3c9926df591c4898 fbbbff0e4fbd1' +
    'e500 fbdc6fd6f8b116074 f3d69ca99643cf532 fbdc6ff1c2803b202 f3f9d3f' +
    '64abb5974d fb9a2d8a721d38a2f fb9c901f56ceca7cd f39e80228d80e9c7e f' +
    '3c949c043a3b907d fb96d9248ebf65717 fbad272616afba482 f3dcac395b65a' +
    'bd5f f3ce919650c187ba5 f3f11ee80c6ff30b1 fbb8d4eef52699929 fbe2f60' +
    'dda99630ef f3c62181088c6e97a f3da5e36789be46aa fbf4a95beb2223919 f' +
    'be0fc822d621722c fbdcb39609b535fe0 f3a42675781d3bef1 fba6020ab85c7' +
    'a517 fbf89bfa582f8464d fb9fd830f4414e4bd fbd791ac0f4ae0952 f3c3671' +
    'bc6af8b167 fba1c27325c618905 fbaa23254df8046ee f3e4e52307b2f09b0|f' +
    '3f8f202a757e3079',
    'prod|fb9a1f0bca9842616 fbf009d48216419c4 fbb11177d47cd30ce fbb4d59' +
    '06fbe39456 f3c2fd4ff32765052 fbd43c7c22314426d fbef1bce704ca83a9 f' +
    '3dc02b0db98df83c fbb64a1c1a768d1f6 f3c9926df591c4898 fbbbff0e4fbd1' +
    'e500 fbdc6fd6f8b116074 f3d69ca99643cf532 fbdc6ff1c2803b202 f3f9d3f' +
    '64abb5974d fb9a2d8a721d38a2f fb9c901f56ceca7cd f39e80228d80e9c7e f' +
    '3c949c043a3b907d fb96d9248ebf65717 fbad272616afba482 f3dcac395b65a' +
    'bd5f f3ce919650c187ba5 f3f11ee80c6ff30b1 fbb8d4eef52699929 fbe2f60' +
    'dda99630ef f3c62181088c6e97a f3da5e36789be46aa fbf4a95beb2223919 f' +
    'be0fc822d621722c fbdcb39609b535fe0 f3a42675781d3bef1 fba6020ab85c7' +
    'a517 fbf89bfa582f8464d fb9fd830f4414e4bd fbd791ac0f4ae0952 f3c3671' +
    'bc6af8b167 fba1c27325c618905 fbaa23254df8046ee f3e4e52307b2f09b0|f' +
    '8000000000000000',
    'dist|fb9a1f0bca9842616 fbf009d48216419c4 fbb11177d47cd30ce fbb4d59' +
    '06fbe39456 f3c2fd4ff32765052 fbd43c7c22314426d fbef1bce704ca83a9 f' +
    '3dc02b0db98df83c fbb64a1c1a768d1f6 f3c9926df591c4898 fbbbff0e4fbd1' +
    'e500 fbdc6fd6f8b116074 f3d69ca99643cf532 fbdc6ff1c2803b202 f3f9d3f' +
    '64abb5974d fb9a2d8a721d38a2f fb9c901f56ceca7cd f39e80228d80e9c7e f' +
    '3c949c043a3b907d fb96d9248ebf65717 fbad272616afba482 f3dcac395b65a' +
    'bd5f f3ce919650c187ba5 f3f11ee80c6ff30b1 fbb8d4eef52699929 fbe2f60' +
    'dda99630ef f3c62181088c6e97a f3da5e36789be46aa fbf4a95beb2223919 f' +
    'be0fc822d621722c fbdcb39609b535fe0 f3a42675781d3bef1 fba6020ab85c7' +
    'a517 fbf89bfa582f8464d fb9fd830f4414e4bd fbd791ac0f4ae0952 f3c3671' +
    'bc6af8b167 fba1c27325c618905 fbaa23254df8046ee f3e4e52307b2f09b0/f' +
    'c0fcd5867ba678f0 fc1171807719c67fe f3f23fb504a13176d f4042bcc6e4b1' +
    '5b98 fbf41799a7f942cdd f40d1f397b3946dc0 f4012527e928d1e10 f41289c' +
    '5b67bc1aee f4040b45e0601d4bc fde99736e790890f9 fbf4b07bc336fb331 f' +
    '403f5d6949bb43d0 fc033942bcbde5620 f4028ba9b8b1219e8 f412dbe6d7806' +
    '3304 f40163fb5230ecfa8 fc043056addf3d7c4 fcf37a0973516f222 f3ee133' +
    '327199c574 f3b92337eff90aabe fbb564c664d45b137 fbbf301b4e5dc69a5 f' +
    '40fdc2c942811ae0 fc0416af5d2da43fa f620959f8ee27df11 f4032a62a617b' +
    '130a f4010cb651e1d5e50 fba141e0590d96dde fc10fb770beec86cc f403d74' +
    'a6d354c7f4 fc0432adb3c9d7c8c fc0226ad3b8f23a56 f4040056b19354cdc f' +
    '40434cf5a64a4ae4 f3c12ad04d648b825 f4031f3d027efd74c f4110ea342fd4' +
    '8a04 f4042be789043ae04 f4035e6e289c0fd00 fa502ea5efa6cd842|f620959' +
    'f8ee27df11',
    'dist|fb9a1f0bca9842616 fbf009d48216419c4 fbb11177d47cd30ce fbb4d59' +
    '06fbe39456 f3c2fd4ff32765052 fbd43c7c22314426d fbef1bce704ca83a9 f' +
    '3dc02b0db98df83c fbb64a1c1a768d1f6 f3c9926df591c4898 fbbbff0e4fbd1' +
    'e500 fbdc6fd6f8b116074 f3d69ca99643cf532 fbdc6ff1c2803b202 f3f9d3f' +
    '64abb5974d fb9a2d8a721d38a2f fb9c901f56ceca7cd f39e80228d80e9c7e f' +
    '3c949c043a3b907d fb96d9248ebf65717 fbad272616afba482 f3dcac395b65a' +
    'bd5f f3ce919650c187ba5 f3f11ee80c6ff30b1 fbb8d4eef52699929 fbe2f60' +
    'dda99630ef f3c62181088c6e97a f3da5e36789be46aa fbf4a95beb2223919 f' +
    'be0fc822d621722c fbdcb39609b535fe0 f3a42675781d3bef1 fba6020ab85c7' +
    'a517 fbf89bfa582f8464d fb9fd830f4414e4bd fbd791ac0f4ae0952 f3c3671' +
    'bc6af8b167 fba1c27325c618905 fbaa23254df8046ee f3e4e52307b2f09b0/f' +
    'bf009d48216419c4 fbb11177d47cd30ce fbb4d5906fbe39456 f3c2fd4ff3276' +
    '5052 fbd43c7c22314426d fbef1bce704ca83a9 f3dc02b0db98df83c fbb64a1' +
    'c1a768d1f6 f3c9926df591c4898 fbbbff0e4fbd1e500 fbdc6fd6f8b116074 f' +
    '3d69ca99643cf532 fbdc6ff1c2803b202 f3f9d3f64abb5974d fb9a2d8a721d3' +
    '8a2f fb9c901f56ceca7cd f39e80228d80e9c7e f3c949c043a3b907d fb96d92' +
    '48ebf65717 fbad272616afba482 f3dcac395b65abd5f f3ce919650c187ba5 f' +
    '3f11ee80c6ff30b1 fbb8d4eef52699929 fbe2f60dda99630ef f3c62181088c6' +
    'e97a f3da5e36789be46aa fbf4a95beb2223919 fbe0fc822d621722c fbdcb39' +
    '609b535fe0 f3a42675781d3bef1 fba6020ab85c7a517 fbf89bfa582f8464d f' +
    'b9fd830f4414e4bd fbd791ac0f4ae0952 f3c3671bc6af8b167 fba1c27325c61' +
    '8905 fbaa23254df8046ee f3e4e52307b2f09b0 fb9a1f0bca9842616|f3fa69a' +
    '95f9ca050d',
    'sumprod|fb9a1f0bca9842616 fbf009d48216419c4 fbb11177d47cd30ce fbb4' +
    'd5906fbe39456 f3c2fd4ff32765052 fbd43c7c22314426d fbef1bce704ca83a' +
    '9 f3dc02b0db98df83c fbb64a1c1a768d1f6 f3c9926df591c4898 fbbbff0e4f' +
    'bd1e500 fbdc6fd6f8b116074 f3d69ca99643cf532 fbdc6ff1c2803b202 f3f9' +
    'd3f64abb5974d fb9a2d8a721d38a2f fb9c901f56ceca7cd f39e80228d80e9c7' +
    'e f3c949c043a3b907d fb96d9248ebf65717 fbad272616afba482 f3dcac395b' +
    '65abd5f f3ce919650c187ba5 f3f11ee80c6ff30b1 fbb8d4eef52699929 fbe2' +
    'f60dda99630ef f3c62181088c6e97a f3da5e36789be46aa fbf4a95beb222391' +
    '9 fbe0fc822d621722c fbdcb39609b535fe0 f3a42675781d3bef1 fba6020ab8' +
    '5c7a517 fbf89bfa582f8464d fb9fd830f4414e4bd fbd791ac0f4ae0952 f3c3' +
    '671bc6af8b167 fba1c27325c618905 fbaa23254df8046ee f3e4e52307b2f09b' +
    '0/fc0fcd5867ba678f0 fc1171807719c67fe f3f23fb504a13176d f4042bcc6e' +
    '4b15b98 fbf41799a7f942cdd f40d1f397b3946dc0 f4012527e928d1e10 f412' +
    '89c5b67bc1aee f4040b45e0601d4bc fde99736e790890f9 fbf4b07bc336fb33' +
    '1 f403f5d6949bb43d0 fc033942bcbde5620 f4028ba9b8b1219e8 f412dbe6d7' +
    '8063304 f40163fb5230ecfa8 fc043056addf3d7c4 fcf37a0973516f222 f3ee' +
    '133327199c574 f3b92337eff90aabe fbb564c664d45b137 fbbf301b4e5dc69a' +
    '5 f40fdc2c942811ae0 fc0416af5d2da43fa f620959f8ee27df11 f4032a62a6' +
    '17b130a f4010cb651e1d5e50 fba141e0590d96dde fc10fb770beec86cc f403' +
    'd74a6d354c7f4 fc0432adb3c9d7c8c fc0226ad3b8f23a56 f4040056b19354cd' +
    'c f40434cf5a64a4ae4 f3c12ad04d648b825 f4031f3d027efd74c f4110ea342' +
    'fd48a04 f4042be789043ae04 f4035e6e289c0fd00 fa502ea5efa6cd842|fdda' +
    '738127fde5c87',
    'sumprod|fb9a1f0bca9842616 fbf009d48216419c4 fbb11177d47cd30ce fbb4' +
    'd5906fbe39456 f3c2fd4ff32765052 fbd43c7c22314426d fbef1bce704ca83a' +
    '9 f3dc02b0db98df83c fbb64a1c1a768d1f6 f3c9926df591c4898 fbbbff0e4f' +
    'bd1e500 fbdc6fd6f8b116074 f3d69ca99643cf532 fbdc6ff1c2803b202 f3f9' +
    'd3f64abb5974d fb9a2d8a721d38a2f fb9c901f56ceca7cd f39e80228d80e9c7' +
    'e f3c949c043a3b907d fb96d9248ebf65717 fbad272616afba482 f3dcac395b' +
    '65abd5f f3ce919650c187ba5 f3f11ee80c6ff30b1 fbb8d4eef52699929 fbe2' +
    'f60dda99630ef f3c62181088c6e97a f3da5e36789be46aa fbf4a95beb222391' +
    '9 fbe0fc822d621722c fbdcb39609b535fe0 f3a42675781d3bef1 fba6020ab8' +
    '5c7a517 fbf89bfa582f8464d fb9fd830f4414e4bd fbd791ac0f4ae0952 f3c3' +
    '671bc6af8b167 fba1c27325c618905 fbaa23254df8046ee f3e4e52307b2f09b' +
    '0/f3e4e52307b2f09b0 fbaa23254df8046ee fba1c27325c618905 f3c3671bc6' +
    'af8b167 fbd791ac0f4ae0952 fb9fd830f4414e4bd fbf89bfa582f8464d fba6' +
    '020ab85c7a517 f3a42675781d3bef1 fbdcb39609b535fe0 fbe0fc822d621722' +
    'c fbf4a95beb2223919 f3da5e36789be46aa f3c62181088c6e97a fbe2f60dda' +
    '99630ef fbb8d4eef52699929 f3f11ee80c6ff30b1 f3ce919650c187ba5 f3dc' +
    'ac395b65abd5f fbad272616afba482 fb96d9248ebf65717 f3c949c043a3b907' +
    'd f39e80228d80e9c7e fb9c901f56ceca7cd fb9a2d8a721d38a2f f3f9d3f64a' +
    'bb5974d fbdc6ff1c2803b202 f3d69ca99643cf532 fbdc6fd6f8b116074 fbbb' +
    'ff0e4fbd1e500 f3c9926df591c4898 fbb64a1c1a768d1f6 f3dc02b0db98df83' +
    'c fbef1bce704ca83a9 fbd43c7c22314426d f3c2fd4ff32765052 fbb4d5906f' +
    'be39456 fbb11177d47cd30ce fbf009d48216419c4 fb9a1f0bca9842616|f3e9' +
    'c880a08a26d11',
    'sumprod|fb9a1f0bca9842616 fbf009d48216419c4 fbb11177d47cd30ce fbb4' +
    'd5906fbe39456 f3c2fd4ff32765052 fbd43c7c22314426d fbef1bce704ca83a' +
    '9 f3dc02b0db98df83c fbb64a1c1a768d1f6 f3c9926df591c4898 fbbbff0e4f' +
    'bd1e500 fbdc6fd6f8b116074 f3d69ca99643cf532 fbdc6ff1c2803b202 f3f9' +
    'd3f64abb5974d fb9a2d8a721d38a2f fb9c901f56ceca7cd f39e80228d80e9c7' +
    'e f3c949c043a3b907d fb96d9248ebf65717 fbad272616afba482 f3dcac395b' +
    '65abd5f f3ce919650c187ba5 f3f11ee80c6ff30b1 fbb8d4eef52699929 fbe2' +
    'f60dda99630ef f3c62181088c6e97a f3da5e36789be46aa fbf4a95beb222391' +
    '9 fbe0fc822d621722c fbdcb39609b535fe0 f3a42675781d3bef1 fba6020ab8' +
    '5c7a517 fbf89bfa582f8464d fb9fd830f4414e4bd fbd791ac0f4ae0952 f3c3' +
    '671bc6af8b167 fba1c27325c618905 fbaa23254df8046ee f3e4e52307b2f09b' +
    '0/f39a1f0bca9842616 f3f009d48216419c4 f3b11177d47cd30ce f3b4d5906f' +
    'be39456 fbc2fd4ff32765052 f3d43c7c22314426d f3ef1bce704ca83a9 fbdc' +
    '02b0db98df83c f3b64a1c1a768d1f6 fbc9926df591c4898 f3bbff0e4fbd1e50' +
    '0 f3dc6fd6f8b116074 fbd69ca99643cf532 f3dc6ff1c2803b202 fbf9d3f64a' +
    'bb5974d f39a2d8a721d38a2f f39c901f56ceca7cd fb9e80228d80e9c7e fbc9' +
    '49c043a3b907d f396d9248ebf65717 f3ad272616afba482 fbdcac395b65abd5' +
    'f fbce919650c187ba5 fbf11ee80c6ff30b1 f3b8d4eef52699929 f3e2f60dda' +
    '99630ef fbc62181088c6e97a fbda5e36789be46aa f3f4a95beb2223919 f3e0' +
    'fc822d621722c f3dcb39609b535fe0 fba42675781d3bef1 f3a6020ab85c7a51' +
    '7 f3f89bfa582f8464d f39fd830f4414e4bd f3d791ac0f4ae0952 fbc3671bc6' +
    'af8b167 f3a1c27325c618905 f3aa23254df8046ee fbe4e52307b2f09b0|fbf4' +
    'feef1fb320ce2',
    'hypots|f3abc33d430f9737c f3bab633e068c2d2d fb9e4173994e5a281 f3a7a' +
    'feb18070c079 fbb9002c314030643 fbce278499db0f903 f39c072db21222418' +
    ' f3dd3dc52efea2039 f3992b5e83de3e9ed fba789381f7452928 f39d500c1d5' +
    '492521 fbb4fd573b01a2e32 fbd35ad0fdaa2bcfb f3efa8155381ab866 f3e8b' +
    '71449241cf9a f3b4baa006783bb0e fb9e261a7dc7b625d fbc29d8d587b187e8' +
    ' f3a2ee5576d14e34f fbf1605cf1dded008 f3dd7ae756754aa5c f3b1476412a' +
    'a870cc fbbc37bd75a6d105b f3ea9b27ac16957fd f3bc358909c0f2a95 f3f09' +
    'ea94d7f100b1 fbc5a0d4851e86b67 f3d1ea282493e5d3f fbab20cd01e4b871e' +
    ' f3e657cbcdd7d447e f3eadd43f3551c9b0 f3eb04e9f1912b215 f3dbdfec334' +
    'a1a633 fb9622796a70ee9e7 f3bba0beb592fb5ac f3c3af0bbf4b0469f f3cad' +
    '2dc3608d0b5e fbdc856144072ddaf f3b9183844897e593 f3d33756d0f3693c1' +
    '|f3f1a668379342c7a',
    'fsum|f3abc33d430f9737c f3bab633e068c2d2d fb9e4173994e5a281 f3a7afe' +
    'b18070c079 fbb9002c314030643 fbce278499db0f903 f39c072db21222418 f' +
    '3dd3dc52efea2039 f3992b5e83de3e9ed fba789381f7452928 f39d500c1d549' +
    '2521 fbb4fd573b01a2e32 fbd35ad0fdaa2bcfb f3efa8155381ab866 f3e8b71' +
    '449241cf9a f3b4baa006783bb0e fb9e261a7dc7b625d fbc29d8d587b187e8 f' +
    '3a2ee5576d14e34f fbf1605cf1dded008 f3dd7ae756754aa5c f3b1476412aa8' +
    '70cc fbbc37bd75a6d105b f3ea9b27ac16957fd f3bc358909c0f2a95 f3f09ea' +
    '94d7f100b1 fbc5a0d4851e86b67 f3d1ea282493e5d3f fbab20cd01e4b871e f' +
    '3e657cbcdd7d447e f3eadd43f3551c9b0 f3eb04e9f1912b215 f3dbdfec334a1' +
    'a633 fb9622796a70ee9e7 f3bba0beb592fb5ac f3c3af0bbf4b0469f f3cad2d' +
    'c3608d0b5e fbdc856144072ddaf f3b9183844897e593 f3d33756d0f3693c1|f' +
    'bedaf7ccb9e71d5d',
    'prod|f3abc33d430f9737c f3bab633e068c2d2d fb9e4173994e5a281 f3a7afe' +
    'b18070c079 fbb9002c314030643 fbce278499db0f903 f39c072db21222418 f' +
    '3dd3dc52efea2039 f3992b5e83de3e9ed fba789381f7452928 f39d500c1d549' +
    '2521 fbb4fd573b01a2e32 fbd35ad0fdaa2bcfb f3efa8155381ab866 f3e8b71' +
    '449241cf9a f3b4baa006783bb0e fb9e261a7dc7b625d fbc29d8d587b187e8 f' +
    '3a2ee5576d14e34f fbf1605cf1dded008 f3dd7ae756754aa5c f3b1476412aa8' +
    '70cc fbbc37bd75a6d105b f3ea9b27ac16957fd f3bc358909c0f2a95 f3f09ea' +
    '94d7f100b1 fbc5a0d4851e86b67 f3d1ea282493e5d3f fbab20cd01e4b871e f' +
    '3e657cbcdd7d447e f3eadd43f3551c9b0 f3eb04e9f1912b215 f3dbdfec334a1' +
    'a633 fb9622796a70ee9e7 f3bba0beb592fb5ac f3c3af0bbf4b0469f f3cad2d' +
    'c3608d0b5e fbdc856144072ddaf f3b9183844897e593 f3d33756d0f3693c1|f' +
    '0000000000000000',
    'dist|f3abc33d430f9737c f3bab633e068c2d2d fb9e4173994e5a281 f3a7afe' +
    'b18070c079 fbb9002c314030643 fbce278499db0f903 f39c072db21222418 f' +
    '3dd3dc52efea2039 f3992b5e83de3e9ed fba789381f7452928 f39d500c1d549' +
    '2521 fbb4fd573b01a2e32 fbd35ad0fdaa2bcfb f3efa8155381ab866 f3e8b71' +
    '449241cf9a f3b4baa006783bb0e fb9e261a7dc7b625d fbc29d8d587b187e8 f' +
    '3a2ee5576d14e34f fbf1605cf1dded008 f3dd7ae756754aa5c f3b1476412aa8' +
    '70cc fbbc37bd75a6d105b f3ea9b27ac16957fd f3bc358909c0f2a95 f3f09ea' +
    '94d7f100b1 fbc5a0d4851e86b67 f3d1ea282493e5d3f fbab20cd01e4b871e f' +
    '3e657cbcdd7d447e f3eadd43f3551c9b0 f3eb04e9f1912b215 f3dbdfec334a1' +
    'a633 fb9622796a70ee9e7 f3bba0beb592fb5ac f3c3af0bbf4b0469f f3cad2d' +
    'c3608d0b5e fbdc856144072ddaf f3b9183844897e593 f3d33756d0f3693c1/f' +
    '40f7e55019dfce20 fb972b7e3061e71ce f4042672c80ea360a f40438122c2a3' +
    'd674 fc0337848442ec88c fc03a2894200ecf21 fc0426c91baedc66d f403e9b' +
    '8d3c412b5c fd6748e4806cb55f6 fc04046755423a813 fc0419a340d93a47f f' +
    'c02905dce9f622b6 fe5589a66c876463b fba128a9bd6fb05e0 f33ba6a06f7a1' +
    'bdaf f4029a634d427d620 f5ae6ffe25a87a00d fc017697c1c81e8a0 f403341' +
    '58546239e4 fb9c3dc1aed183af1 f3dfe431c5ac351ba fc02a5dbfc0c313f8 f' +
    'bb212e046909e5e0 fbbb45625f5f0e9af fa577f14016c6abed fc03a59b52c2d' +
    '6362 f8c80f475d00b349e fc0331a26213e5ab8 fc1229982c0630898 fc01a03' +
    '2e6ee76a50 f40439c71bf1725c4 fc0409a3ba8d734ec fc035b325da3ab862 f' +
    'c027926fe4c11e54 fc042ae1b9960a601 fc03a24fc1354de01 f41198a960b68' +
    'ae7c feae0133133892824 f403369059b48f794 fc017c4f0ada03560|f6ae013' +
    '3133892824',
    'dist|f3abc33d430f9737c f3bab633e068c2d2d fb9e4173994e5a281 f3a7afe' +
    'b18070c079 fbb9002c314030643 fbce278499db0f903 f39c072db21222418 f' +
    '3dd3dc52efea2039 f3992b5e83de3e9ed fba789381f7452928 f39d500c1d549' +
    '2521 fbb4fd573b01a2e32 fbd35ad0fdaa2bcfb f3efa8155381ab866 f3e8b71' +
    '449241cf9a f3b4baa006783bb0e fb9e261a7dc7b625d fbc29d8d587b187e8 f' +
    '3a2ee5576d14e34f fbf1605cf1dded008 f3dd7ae756754aa5c f3b1476412aa8' +
    '70cc fbbc37bd75a6d105b f3ea9b27ac16957fd f3bc358909c0f2a95 f3f09ea' +
    '94d7f100b1 fbc5a0d4851e86b67 f3d1ea282493e5d3f fbab20cd01e4b871e f' +
    '3e657cbcdd7d447e f3eadd43f3551c9b0 f3eb04e9f1912b215 f3dbdfec334a1' +
    'a633 fb9622796a70ee9e7 f3bba0beb592fb5ac f3c3af0bbf4b0469f f3cad2d' +
    'c3608d0b5e fbdc856144072ddaf f3b9183844897e593 f3d33756d0f3693c1/f' +
    '3bab633e068c2d2d fb9e4173994e5a281 f3a7afeb18070c079 fbb9002c31403' +
    '0643 fbce278499db0f903 f39c072db21222418 f3dd3dc52efea2039 f3992b5' +
    'e83de3e9ed fba789381f7452928 f39d500c1d5492521 fbb4fd573b01a2e32 f' +
    'bd35ad0fdaa2bcfb f3efa8155381ab866 f3e8b71449241cf9a f3b4baa006783' +
    'bb0e fb9e261a7dc7b625d fbc29d8d587b187e8 f3a2ee5576d14e34f fbf1605' +
    'cf1dded008 f3dd7ae756754aa5c f3b1476412aa870cc fbbc37bd75a6d105b f' +
    '3ea9b27ac16957fd f3bc358909c0f2a95 f3f09ea94d7f100b1 fbc5a0d4851e8' +
    '6b67 f3d1ea282493e5d3f fbab20cd01e4b871e f3e657cbcdd7d447e f3eadd4' +
    '3f3551c9b0 f3eb04e9f1912b215 f3dbdfec334a1a633 fb9622796a70ee9e7 f' +
    '3bba0beb592fb5ac f3c3af0bbf4b0469f f3cad2dc3608d0b5e fbdc856144072' +
    'ddaf f3b9183844897e593 f3d33756d0f3693c1 f3abc33d430f9737c|f3f22a9' +
    '900d25cd9d',
    'sumprod|f3abc33d430f9737c f3bab633e068c2d2d fb9e4173994e5a281 f3a7' +
    'afeb18070c079 fbb9002c314030643 fbce278499db0f903 f39c072db2122241' +
    '8 f3dd3dc52efea2039 f3992b5e83de3e9ed fba789381f7452928 f39d500c1d' +
    '5492521 fbb4fd573b01a2e32 fbd35ad0fdaa2bcfb f3efa8155381ab866 f3e8' +
    'b71449241cf9a f3b4baa006783bb0e fb9e261a7dc7b625d fbc29d8d587b187e' +
    '8 f3a2ee5576d14e34f fbf1605cf1dded008 f3dd7ae756754aa5c f3b1476412' +
    'aa870cc fbbc37bd75a6d105b f3ea9b27ac16957fd f3bc358909c0f2a95 f3f0' +
    '9ea94d7f100b1 fbc5a0d4851e86b67 f3d1ea282493e5d3f fbab20cd01e4b871' +
    'e f3e657cbcdd7d447e f3eadd43f3551c9b0 f3eb04e9f1912b215 f3dbdfec33' +
    '4a1a633 fb9622796a70ee9e7 f3bba0beb592fb5ac f3c3af0bbf4b0469f f3ca' +
    'd2dc3608d0b5e fbdc856144072ddaf f3b9183844897e593 f3d33756d0f3693c' +
    '1/f40f7e55019dfce20 fb972b7e3061e71ce f4042672c80ea360a f40438122c' +
    '2a3d674 fc0337848442ec88c fc03a2894200ecf21 fc0426c91baedc66d f403' +
    'e9b8d3c412b5c fd6748e4806cb55f6 fc04046755423a813 fc0419a340d93a47' +
    'f fc02905dce9f622b6 fe5589a66c876463b fba128a9bd6fb05e0 f33ba6a06f' +
    '7a1bdaf f4029a634d427d620 f5ae6ffe25a87a00d fc017697c1c81e8a0 f403' +
    '34158546239e4 fb9c3dc1aed183af1 f3dfe431c5ac351ba fc02a5dbfc0c313f' +
    '8 fbb212e046909e5e0 fbbb45625f5f0e9af fa577f14016c6abed fc03a59b52' +
    'c2d6362 f8c80f475d00b349e fc0331a26213e5ab8 fc1229982c0630898 fc01' +
    'a032e6ee76a50 f40439c71bf1725c4 fc0409a3ba8d734ec fc035b325da3ab86' +
    '2 fc027926fe4c11e54 fc042ae1b9960a601 fc03a24fc1354de01 f41198a960' +
    'b68ae7c feae0133133892824 f403369059b48f794 fc017c4f0ada03560|f68b' +
    '873454e806a1f',
    'sumprod|f3abc33d430f9737c f3bab633e068c2d2d fb9e4173994e5a281 f3a7' +
    'afeb18070c079 fbb9002c314030643 fbce278499db0f903 f39c072db2122241' +
    '8 f3dd3dc52efea2039 f3992b5e83de3e9ed fba789381f7452928 f39d500c1d' +
    '5492521 fbb4fd573b01a2e32 fbd35ad0fdaa2bcfb f3efa8155381ab866 f3e8' +
    'b71449241cf9a f3b4baa006783bb0e fb9e261a7dc7b625d fbc29d8d587b187e' +
    '8 f3a2ee5576d14e34f fbf1605cf1dded008 f3dd7ae756754aa5c f3b1476412' +
    'aa870cc fbbc37bd75a6d105b f3ea9b27ac16957fd f3bc358909c0f2a95 f3f0' +
    '9ea94d7f100b1 fbc5a0d4851e86b67 f3d1ea282493e5d3f fbab20cd01e4b871' +
    'e f3e657cbcdd7d447e f3eadd43f3551c9b0 f3eb04e9f1912b215 f3dbdfec33' +
    '4a1a633 fb9622796a70ee9e7 f3bba0beb592fb5ac f3c3af0bbf4b0469f f3ca' +
    'd2dc3608d0b5e fbdc856144072ddaf f3b9183844897e593 f3d33756d0f3693c' +
    '1/f3d33756d0f3693c1 f3b9183844897e593 fbdc856144072ddaf f3cad2dc36' +
    '08d0b5e f3c3af0bbf4b0469f f3bba0beb592fb5ac fb9622796a70ee9e7 f3db' +
    'dfec334a1a633 f3eb04e9f1912b215 f3eadd43f3551c9b0 f3e657cbcdd7d447' +
    'e fbab20cd01e4b871e f3d1ea282493e5d3f fbc5a0d4851e86b67 f3f09ea94d' +
    '7f100b1 f3bc358909c0f2a95 f3ea9b27ac16957fd fbbc37bd75a6d105b f3b1' +
    '476412aa870cc f3dd7ae756754aa5c fbf1605cf1dded008 f3a2ee5576d14e34' +
    'f fbc29d8d587b187e8 fb9e261a7dc7b625d f3b4baa006783bb0e f3e8b71449' +
    '241cf9a f3efa8155381ab866 fbd35ad0fdaa2bcfb fbb4fd573b01a2e32 f39d' +
    '500c1d5492521 fba789381f7452928 f3992b5e83de3e9ed f3dd3dc52efea203' +
    '9 f39c072db21222418 fbce278499db0f903 fbb9002c314030643 f3a7afeb18' +
    '070c079 fb9e4173994e5a281 f3bab633e068c2d2d f3abc33d430f9737c|f3db' +
    '635966d7f058d',
    'sumprod|f3abc33d430f9737c f3bab633e068c2d2d fb9e4173994e5a281 f3a7' +
    'afeb18070c079 fbb9002c314030643 fbce278499db0f903 f39c072db2122241' +
    '8 f3dd3dc52efea2039 f3992b5e83de3e9ed fba789381f7452928 f39d500c1d' +
    '5492521 fbb4fd573b01a2e32 fbd35ad0fdaa2bcfb f3efa8155381ab866 f3e8' +
    'b71449241cf9a f3b4baa006783bb0e fb9e261a7dc7b625d fbc29d8d587b187e' +
    '8 f3a2ee5576d14e34f fbf1605cf1dded008 f3dd7ae756754aa5c f3b1476412' +
    'aa870cc fbbc37bd75a6d105b f3ea9b27ac16957fd f3bc358909c0f2a95 f3f0' +
    '9ea94d7f100b1 fbc5a0d4851e86b67 f3d1ea282493e5d3f fbab20cd01e4b871' +
    'e f3e657cbcdd7d447e f3eadd43f3551c9b0 f3eb04e9f1912b215 f3dbdfec33' +
    '4a1a633 fb9622796a70ee9e7 f3bba0beb592fb5ac f3c3af0bbf4b0469f f3ca' +
    'd2dc3608d0b5e fbdc856144072ddaf f3b9183844897e593 f3d33756d0f3693c' +
    '1/fbabc33d430f9737c fbbab633e068c2d2d f39e4173994e5a281 fba7afeb18' +
    '070c079 f3b9002c314030643 f3ce278499db0f903 fb9c072db21222418 fbdd' +
    '3dc52efea2039 fb992b5e83de3e9ed f3a789381f7452928 fb9d500c1d549252' +
    '1 f3b4fd573b01a2e32 f3d35ad0fdaa2bcfb fbefa8155381ab866 fbe8b71449' +
    '241cf9a fbb4baa006783bb0e f39e261a7dc7b625d f3c29d8d587b187e8 fba2' +
    'ee5576d14e34f f3f1605cf1dded008 fbdd7ae756754aa5c fbb1476412aa870c' +
    'c f3bc37bd75a6d105b fbea9b27ac16957fd fbbc358909c0f2a95 fbf09ea94d' +
    '7f100b1 f3c5a0d4851e86b67 fbd1ea282493e5d3f f3ab20cd01e4b871e fbe6' +
    '57cbcdd7d447e fbeadd43f3551c9b0 fbeb04e9f1912b215 fbdbdfec334a1a63' +
    '3 f39622796a70ee9e7 fbbba0beb592fb5ac fbc3af0bbf4b0469f fbcad2dc36' +
    '08d0b5e f3dc856144072ddaf fbb9183844897e593 fbd33756d0f3693c1|fbe4' +
    '5c7de0d359f08',
    'hypots|f3af1bffd669e3a02 f3ed79e3a44a6f992 f3e28c6102de6de10 fba0a' +
    'ab38eb40f658 f3cd01d2ecccf12a0 fbd658b27a5fa023d fbb58d9438137ed64' +
    ' fbcd5f3076128b2af f3c6e79aad0decff3 fbf777e43f20eceac f3dd5a2a7ad' +
    '886c3f f3ae6f945c3b8a818 f3e2eb5970074e38d f3db9f6e745fb2763 f3b62' +
    'dcd5b3049041 fbdaef6402ffc703c f3eb33261abedf180 f3c5adb143ffb6764' +
    ' f3d5c36a1136e6486 f3b818dbdef9a7998 f3cca19a91cfbb4a4 fbe3fe5e314' +
    'af443e f3dc5a0227a61d6ab f3df7517d13772e69 f3a74140b0196ddf1 fbddb' +
    '04da56403f30 fbb9028630feff238 fbcb54c7d004a5330 f3bfa9e1d7b64e39e' +
    ' fbe3b83ecf2019544 fb9b350dc9579f99d fbeb19ec442d6727c fb9d3e46ca4' +
    '3451bb fb9de0a09bce3514d f3cc413fa35a1a744 fbaeba205db072f54 f3d0f' +
    '7dceb46946c0 f3be116c73a457c5e f3befd0736f5eca77 fbae4e112716169c7' +
    '|f3f777e44be753c5b',
    'fsum|f3af1bffd669e3a02 f3ed79e3a44a6f992 f3e28c6102de6de10 fba0aab' +
    '38eb40f658 f3cd01d2ecccf12a0 fbd658b27a5fa023d fbb58d9438137ed64 f' +
    'bcd5f3076128b2af f3c6e79aad0decff3 fbf777e43f20eceac f3dd5a2a7ad88' +
    '6c3f f3ae6f945c3b8a818 f3e2eb5970074e38d f3db9f6e745fb2763 f3b62dc' +
    'd5b3049041 fbdaef6402ffc703c f3eb33261abedf180 f3c5adb143ffb6764 f' +
    '3d5c36a1136e6486 f3b818dbdef9a7998 f3cca19a91cfbb4a4 fbe3fe5e314af' +
    '443e f3dc5a0227a61d6ab f3df7517d13772e69 f3a74140b0196ddf1 fbddb04' +
    'da56403f30 fbb9028630feff238 fbcb54c7d004a5330 f3bfa9e1d7b64e39e f' +
    'be3b83ecf2019544 fb9b350dc9579f99d fbeb19ec442d6727c fb9d3e46ca434' +
    '51bb fb9de0a09bce3514d f3cc413fa35a1a744 fbaeba205db072f54 f3d0f7d' +
    'ceb46946c0 f3be116c73a457c5e f3befd0736f5eca77 fbae4e112716169c7|f' +
    'bf7778450b159f21',
    'prod|f3af1bffd669e3a02 f3ed79e3a44a6f992 f3e28c6102de6de10 fba0aab' +
    '38eb40f658 f3cd01d2ecccf12a0 fbd658b27a5fa023d fbb58d9438137ed64 f' +
    'bcd5f3076128b2af f3c6e79aad0decff3 fbf777e43f20eceac f3dd5a2a7ad88' +
    '6c3f f3ae6f945c3b8a818 f3e2eb5970074e38d f3db9f6e745fb2763 f3b62dc' +
    'd5b3049041 fbdaef6402ffc703c f3eb33261abedf180 f3c5adb143ffb6764 f' +
    '3d5c36a1136e6486 f3b818dbdef9a7998 f3cca19a91cfbb4a4 fbe3fe5e314af' +
    '443e f3dc5a0227a61d6ab f3df7517d13772e69 f3a74140b0196ddf1 fbddb04' +
    'da56403f30 fbb9028630feff238 fbcb54c7d004a5330 f3bfa9e1d7b64e39e f' +
    'be3b83ecf2019544 fb9b350dc9579f99d fbeb19ec442d6727c fb9d3e46ca434' +
    '51bb fb9de0a09bce3514d f3cc413fa35a1a744 fbaeba205db072f54 f3d0f7d' +
    'ceb46946c0 f3be116c73a457c5e f3befd0736f5eca77 fbae4e112716169c7|f' +
    '8000000000000000',
    'dist|f3af1bffd669e3a02 f3ed79e3a44a6f992 f3e28c6102de6de10 fba0aab' +
    '38eb40f658 f3cd01d2ecccf12a0 fbd658b27a5fa023d fbb58d9438137ed64 f' +
    'bcd5f3076128b2af f3c6e79aad0decff3 fbf777e43f20eceac f3dd5a2a7ad88' +
    '6c3f f3ae6f945c3b8a818 f3e2eb5970074e38d f3db9f6e745fb2763 f3b62dc' +
    'd5b3049041 fbdaef6402ffc703c f3eb33261abedf180 f3c5adb143ffb6764 f' +
    '3d5c36a1136e6486 f3b818dbdef9a7998 f3cca19a91cfbb4a4 fbe3fe5e314af' +
    '443e f3dc5a0227a61d6ab f3df7517d13772e69 f3a74140b0196ddf1 fbddb04' +
    'da56403f30 fbb9028630feff238 fbcb54c7d004a5330 f3bfa9e1d7b64e39e f' +
    'be3b83ecf2019544 fb9b350dc9579f99d fbeb19ec442d6727c fb9d3e46ca434' +
    '51bb fb9de0a09bce3514d f3cc413fa35a1a744 fbaeba205db072f54 f3d0f7d' +
    'ceb46946c0 f3be116c73a457c5e f3befd0736f5eca77 fbae4e112716169c7/f' +
    'c04346eab927630d fc026b44ea46d3bac f29f2a825454efa6e f40436d71b179' +
    'a0da fc124fc8e159d3620 f40254ceb05043d78 fbf82b1b076968f80 f02ef79' +
    '03f4c4669a fc3aebd12dca90d27 f400cef0bac4bbf40 fc02cc125cdcf5cbc f' +
    'c02c51d5c673324c f4026460a2248a668 f5067b573b5ba92c8 f403cd6a7502a' +
    '5850 f404216d54bbe110e f3cc7e1326438c4a6 fc0428d4b63e7cc76 f3f80f5' +
    '960c18d81f f3dcdb707c8a1deb1 fbe95fac4c0352795 f4129f2aa1f191c9e f' +
    'daf921d59f77a8d8 fc02d2a51e3b3ab9c f4105cabb5a760148 f9ab75e84c52c' +
    '1d20 f4042c9f8c228b236 f3bfb739f5034fa7c f55645e8926dfbf0e f4120d3' +
    'd8dc458f22 fa7a4542f7ec0a815 f3c2e50700e4a3e57 f3e929e9f310ecf91 f' +
    '3974e5429c6b85bc f15a10e4b97b6679e f411f3cddac54b90c f404268817480' +
    '5c56 fbb87539ca8751f53 fc0372ec685b29128 f16906278a08ca8c3|f5af921' +
    'd59f77a8d8',
    'dist|f3af1bffd669e3a02 f3ed79e3a44a6f992 f3e28c6102de6de10 fba0aab' +
    '38eb40f658 f3cd01d2ecccf12a0 fbd658b27a5fa023d fbb58d9438137ed64 f' +
    'bcd5f3076128b2af f3c6e79aad0decff3 fbf777e43f20eceac f3dd5a2a7ad88' +
    '6c3f f3ae6f945c3b8a818 f3e2eb5970074e38d f3db9f6e745fb2763 f3b62dc' +
    'd5b3049041 fbdaef6402ffc703c f3eb33261abedf180 f3c5adb143ffb6764 f' +
    '3d5c36a1136e6486 f3b818dbdef9a7998 f3cca19a91cfbb4a4 fbe3fe5e314af' +
    '443e f3dc5a0227a61d6ab f3df7517d13772e69 f3a74140b0196ddf1 fbddb04' +
    'da56403f30 fbb9028630feff238 fbcb54c7d004a5330 f3bfa9e1d7b64e39e f' +
    'be3b83ecf2019544 fb9b350dc9579f99d fbeb19ec442d6727c fb9d3e46ca434' +
    '51bb fb9de0a09bce3514d f3cc413fa35a1a744 fbaeba205db072f54 f3d0f7d' +
    'ceb46946c0 f3be116c73a457c5e f3befd0736f5eca77 fbae4e112716169c7/f' +
    '3ed79e3a44a6f992 f3e28c6102de6de10 fba0aab38eb40f658 f3cd01d2ecccf' +
    '12a0 fbd658b27a5fa023d fbb58d9438137ed64 fbcd5f3076128b2af f3c6e79' +
    'aad0decff3 fbf777e43f20eceac f3dd5a2a7ad886c3f f3ae6f945c3b8a818 f' +
    '3e2eb5970074e38d f3db9f6e745fb2763 f3b62dcd5b3049041 fbdaef6402ffc' +
    '703c f3eb33261abedf180 f3c5adb143ffb6764 f3d5c36a1136e6486 f3b818d' +
    'bdef9a7998 f3cca19a91cfbb4a4 fbe3fe5e314af443e f3dc5a0227a61d6ab f' +
    '3df7517d13772e69 f3a74140b0196ddf1 fbddb04da56403f30 fbb9028630fef' +
    'f238 fbcb54c7d004a5330 f3bfa9e1d7b64e39e fbe3b83ecf2019544 fb9b350' +
    'dc9579f99d fbeb19ec442d6727c fb9d3e46ca43451bb fb9de0a09bce3514d f' +
    '3cc413fa35a1a744 fbaeba205db072f54 f3d0f7dceb46946c0 f3be116c73a45' +
    '7c5e f3befd0736f5eca77 fbae4e112716169c7 f3af1bffd669e3a02|f3f809c' +
    'bae73429cd',
    'sumprod|f3af1bffd669e3a02 f3ed79e3a44a6f992 f3e28c6102de6de10 fba0' +
    'aab38eb40f658 f3cd01d2ecccf12a0 fbd658b27a5fa023d fbb58d9438137ed6' +
    '4 fbcd5f3076128b2af f3c6e79aad0decff3 fbf777e43f20eceac f3dd5a2a7a' +
    'd886c3f f3ae6f945c3b8a818 f3e2eb5970074e38d f3db9f6e745fb2763 f3b6' +
    '2dcd5b3049041 fbdaef6402ffc703c f3eb33261abedf180 f3c5adb143ffb676' +
    '4 f3d5c36a1136e6486 f3b818dbdef9a7998 f3cca19a91cfbb4a4 fbe3fe5e31' +
    '4af443e f3dc5a0227a61d6ab f3df7517d13772e69 f3a74140b0196ddf1 fbdd' +
    'b04da56403f30 fbb9028630feff238 fbcb54c7d004a5330 f3bfa9e1d7b64e39' +
    'e fbe3b83ecf2019544 fb9b350dc9579f99d fbeb19ec442d6727c fb9d3e46ca' +
    '43451bb fb9de0a09bce3514d f3cc413fa35a1a744 fbaeba205db072f54 f3d0' +
    'f7dceb46946c0 f3be116c73a457c5e f3befd0736f5eca77 fbae4e112716169c' +
    '7/fc04346eab927630d fc026b44ea46d3bac f29f2a825454efa6e f40436d71b' +
    '179a0da fc124fc8e159d3620 f40254ceb05043d78 fbf82b1b076968f80 f02e' +
    'f7903f4c4669a fc3aebd12dca90d27 f400cef0bac4bbf40 fc02cc125cdcf5cb' +
    'c fc02c51d5c673324c f4026460a2248a668 f5067b573b5ba92c8 f403cd6a75' +
    '02a5850 f404216d54bbe110e f3cc7e1326438c4a6 fc0428d4b63e7cc76 f3f8' +
    '0f5960c18d81f f3dcdb707c8a1deb1 fbe95fac4c0352795 f4129f2aa1f191c9' +
    'e fdaf921d59f77a8d8 fc02d2a51e3b3ab9c f4105cabb5a760148 f9ab75e84c' +
    '52c1d20 f4042c9f8c228b236 f3bfb739f5034fa7c f55645e8926dfbf0e f412' +
    '0d3d8dc458f22 fa7a4542f7ec0a815 f3c2e50700e4a3e57 f3e929e9f310ecf9' +
    '1 f3974e5429c6b85bc f15a10e4b97b6679e f411f3cddac54b90c f404268817' +
    '4805c56 fbb87539ca8751f53 fc0372ec685b29128 f16906278a08ca8c3|fd8d' +
    '0fbf870d4ac21',
    'sumprod|f3af1bffd669e3a02 f3ed79e3a44a6f992 f3e28c6102de6de10 fba0' +
    'aab38eb40f658 f3cd01d2ecccf12a0 fbd658b27a5fa023d fbb58d9438137ed6' +
    '4 fbcd5f3076128b2af f3c6e79aad0decff3 fbf777e43f20eceac f3dd5a2a7a' +
    'd886c3f f3ae6f945c3b8a818 f3e2eb5970074e38d f3db9f6e745fb2763 f3b6' +
    '2dcd5b3049041 fbdaef6402ffc703c f3eb33261abedf180 f3c5adb143ffb676' +
    '4 f3d5c36a1136e6486 f3b818dbdef9a7998 f3cca19a91cfbb4a4 fbe3fe5e31' +
    '4af443e f3dc5a0227a61d6ab f3df7517d13772e69 f3a74140b0196ddf1 fbdd' +
    'b04da56403f30 fbb9028630feff238 fbcb54c7d004a5330 f3bfa9e1d7b64e39' +
    'e fbe3b83ecf2019544 fb9b350dc9579f99d fbeb19ec442d6727c fb9d3e46ca' +
    '43451bb fb9de0a09bce3514d f3cc413fa35a1a744 fbaeba205db072f54 f3d0' +
    'f7dceb46946c0 f3be116c73a457c5e f3befd0736f5eca77 fbae4e112716169c' +
    '7/fbae4e112716169c7 f3befd0736f5eca77 f3be116c73a457c5e f3d0f7dceb' +
    '46946c0 fbaeba205db072f54 f3cc413fa35a1a744 fb9de0a09bce3514d fb9d' +
    '3e46ca43451bb fbeb19ec442d6727c fb9b350dc9579f99d fbe3b83ecf201954' +
    '4 f3bfa9e1d7b64e39e fbcb54c7d004a5330 fbb9028630feff238 fbddb04da5' +
    '6403f30 f3a74140b0196ddf1 f3df7517d13772e69 f3dc5a0227a61d6ab fbe3' +
    'fe5e314af443e f3cca19a91cfbb4a4 f3b818dbdef9a7998 f3d5c36a1136e648' +
    '6 f3c5adb143ffb6764 f3eb33261abedf180 fbdaef6402ffc703c f3b62dcd5b' +
    '3049041 f3db9f6e745fb2763 f3e2eb5970074e38d f3ae6f945c3b8a818 f3dd' +
    '5a2a7ad886c3f fbf777e43f20eceac f3c6e79aad0decff3 fbcd5f3076128b2a' +
    'f fbb58d9438137ed64 fbd658b27a5fa023d f3cd01d2ecccf12a0 fba0aab38e' +
    'b40f658 f3e28c6102de6de10 f3ed79e3a44a6f992 f3af1bffd669e3a02|f3cc' +
    'bf0d62d4dbcc5',
    'sumprod|f3af1bffd669e3a02 f3ed79e3a44a6f992 f3e28c6102de6de10 fba0' +
    'aab38eb40f658 f3cd01d2ecccf12a0 fbd658b27a5fa023d fbb58d9438137ed6' +
    '4 fbcd5f3076128b2af f3c6e79aad0decff3 fbf777e43f20eceac f3dd5a2a7a' +
    'd886c3f f3ae6f945c3b8a818 f3e2eb5970074e38d f3db9f6e745fb2763 f3b6' +
    '2dcd5b3049041 fbdaef6402ffc703c f3eb33261abedf180 f3c5adb143ffb676' +
    '4 f3d5c36a1136e6486 f3b818dbdef9a7998 f3cca19a91cfbb4a4 fbe3fe5e31' +
    '4af443e f3dc5a0227a61d6ab f3df7517d13772e69 f3a74140b0196ddf1 fbdd' +
    'b04da56403f30 fbb9028630feff238 fbcb54c7d004a5330 f3bfa9e1d7b64e39' +
    'e fbe3b83ecf2019544 fb9b350dc9579f99d fbeb19ec442d6727c fb9d3e46ca' +
    '43451bb fb9de0a09bce3514d f3cc413fa35a1a744 fbaeba205db072f54 f3d0' +
    'f7dceb46946c0 f3be116c73a457c5e f3befd0736f5eca77 fbae4e112716169c' +
    '7/fbaf1bffd669e3a02 fbed79e3a44a6f992 fbe28c6102de6de10 f3a0aab38e' +
    'b40f658 fbcd01d2ecccf12a0 f3d658b27a5fa023d f3b58d9438137ed64 f3cd' +
    '5f3076128b2af fbc6e79aad0decff3 f3f777e43f20eceac fbdd5a2a7ad886c3' +
    'f fbae6f945c3b8a818 fbe2eb5970074e38d fbdb9f6e745fb2763 fbb62dcd5b' +
    '3049041 f3daef6402ffc703c fbeb33261abedf180 fbc5adb143ffb6764 fbd5' +
    'c36a1136e6486 fbb818dbdef9a7998 fbcca19a91cfbb4a4 f3e3fe5e314af443' +
    'e fbdc5a0227a61d6ab fbdf7517d13772e69 fba74140b0196ddf1 f3ddb04da5' +
    '6403f30 f3b9028630feff238 f3cb54c7d004a5330 fbbfa9e1d7b64e39e f3e3' +
    'b83ecf2019544 f39b350dc9579f99d f3eb19ec442d6727c f39d3e46ca43451b' +
    'b f39de0a09bce3514d fbcc413fa35a1a744 f3aeba205db072f54 fbd0f7dceb' +
    '46946c0 fbbe116c73a457c5e fbbefd0736f5eca77 f3ae4e112716169c7|fbf0' +
    '13f750fb80fde',
    'hypots|f393167dab80ee9d5 f3fa5c6bc9343dc04 fbfa0fcb857010810 f3b41' +
    'a966adaa3dd7 f3f069dd70a6e6c57 fb9b08fe4b9f8279c fb9a240af5d972d34' +
    ' fbcc0aa9cc450e0fa fbe0095ef62199464 fb9b0b10cc18518db fbea74f4ada' +
    '5c9498 f3fb8467575ec374f f3f533f3a3f87c400 fb9aa9044f303a7d2 f3dd4' +
    'f327dfe11a73 f3da0ab1f547c1c43 f3a85dbcb379018b8 f3aa099c107fcb993' +
    ' f3d338093ba7a9310 fbfa107d004952fcd f3f174710154dc74a fbf2b846419' +
    '2a599a f3ab8869faa2ef4b9 f3d27d77095a0e47b f3e4414210019531d f3e8f' +
    '35130ffe4766 fba796ad20df7e3b2 f3aa0b145a91e98e0 f3e56e20cef3c6d10' +
    ' fbd90cafa8779560c f3a3082c29ab45f54 f3bf6c32d629c693f fbf3e198bd4' +
    '64f619 f3a855668a62c49de f3993562f2a8d27d3 fbe3315da74aea949 fb9bc' +
    '37f1f67f7855 fbb06dbd419775657 fbc8002e5429b53cd fba5e18a3bba880d6' +
    '|f3fbd33034dcf5d53',
    'fsum|f393167dab80ee9d5 f3fa5c6bc9343dc04 fbfa0fcb857010810 f3b41a9' +
    '66adaa3dd7 f3f069dd70a6e6c57 fb9b08fe4b9f8279c fb9a240af5d972d34 f' +
    'bcc0aa9cc450e0fa fbe0095ef62199464 fb9b0b10cc18518db fbea74f4ada5c' +
    '9498 f3fb8467575ec374f f3f533f3a3f87c400 fb9aa9044f303a7d2 f3dd4f3' +
    '27dfe11a73 f3da0ab1f547c1c43 f3a85dbcb379018b8 f3aa099c107fcb993 f' +
    '3d338093ba7a9310 fbfa107d004952fcd f3f174710154dc74a fbf2b8464192a' +
    '599a f3ab8869faa2ef4b9 f3d27d77095a0e47b f3e4414210019531d f3e8f35' +
    '130ffe4766 fba796ad20df7e3b2 f3aa0b145a91e98e0 f3e56e20cef3c6d10 f' +
    'bd90cafa8779560c f3a3082c29ab45f54 f3bf6c32d629c693f fbf3e198bd464' +
    'f619 f3a855668a62c49de f3993562f2a8d27d3 fbe3315da74aea949 fb9bc37' +
    'f1f67f7855 fbb06dbd419775657 fbc8002e5429b53cd fba5e18a3bba880d6|f' +
    '3fb2514ee9a3b076',
    'prod|f393167dab80ee9d5 f3fa5c6bc9343dc04 fbfa0fcb857010810 f3b41a9' +
    '66adaa3dd7 f3f069dd70a6e6c57 fb9b08fe4b9f8279c fb9a240af5d972d34 f' +
    'bcc0aa9cc450e0fa fbe0095ef62199464 fb9b0b10cc18518db fbea74f4ada5c' +
    '9498 f3fb8467575ec374f f3f533f3a3f87c400 fb9aa9044f303a7d2 f3dd4f3' +
    '27dfe11a73 f3da0ab1f547c1c43 f3a85dbcb379018b8 f3aa099c107fcb993 f' +
    '3d338093ba7a9310 fbfa107d004952fcd f3f174710154dc74a fbf2b8464192a' +
    '599a f3ab8869faa2ef4b9 f3d27d77095a0e47b f3e4414210019531d f3e8f35' +
    '130ffe4766 fba796ad20df7e3b2 f3aa0b145a91e98e0 f3e56e20cef3c6d10 f' +
    'bd90cafa8779560c f3a3082c29ab45f54 f3bf6c32d629c693f fbf3e198bd464' +
    'f619 f3a855668a62c49de f3993562f2a8d27d3 fbe3315da74aea949 fb9bc37' +
    'f1f67f7855 fbb06dbd419775657 fbc8002e5429b53cd fba5e18a3bba880d6|f' +
    '0000000000000000',
    'dist|f393167dab80ee9d5 f3fa5c6bc9343dc04 fbfa0fcb857010810 f3b41a9' +
    '66adaa3dd7 f3f069dd70a6e6c57 fb9b08fe4b9f8279c fb9a240af5d972d34 f' +
    'bcc0aa9cc450e0fa fbe0095ef62199464 fb9b0b10cc18518db fbea74f4ada5c' +
    '9498 f3fb8467575ec374f f3f533f3a3f87c400 fb9aa9044f303a7d2 f3dd4f3' +
    '27dfe11a73 f3da0ab1f547c1c43 f3a85dbcb379018b8 f3aa099c107fcb993 f' +
    '3d338093ba7a9310 fbfa107d004952fcd f3f174710154dc74a fbf2b8464192a' +
    '599a f3ab8869faa2ef4b9 f3d27d77095a0e47b f3e4414210019531d f3e8f35' +
    '130ffe4766 fba796ad20df7e3b2 f3aa0b145a91e98e0 f3e56e20cef3c6d10 f' +
    'bd90cafa8779560c f3a3082c29ab45f54 f3bf6c32d629c693f fbf3e198bd464' +
    'f619 f3a855668a62c49de f3993562f2a8d27d3 fbe3315da74aea949 fb9bc37' +
    'f1f67f7855 fbb06dbd419775657 fbc8002e5429b53cd fba5e18a3bba880d6/f' +
    '72451e2205437432 f401b76b07403b300 fc01225f4cfa3fcd0 f3dacbf2e2977' +
    '42fc fbaecb9fd7fe9a009 f3ffb32e06abae9c0 fc0363e60663e4ed2 fc1241d' +
    '97c583d219 fc000b6393508a320 f402853bd69d85dc8 fe9c9ec8fe2c1f2be f' +
    'be0b8669c17d6ab8 f3451da129e34eb98 ff647f7b1aa690d8e fbf506be85dd4' +
    '4860 fbc2f10a503aa0a2f fa98a7b1137841c5e fc020ed48112df860 fc11b4e' +
    '7abc961a88 f412438a9a3d7bd62 f8002f5867ec28ba1 fbf498eb3b3e96671 f' +
    '41163ea61f4f617c f41089dd2fb5e0bd8 fc03829952ec0ffa0 f9d0539691ff0' +
    '2267 fc124ce52bd67cbe8 f40d4848b8d8f3ae0 fbe635b337eadf637 f402914' +
    'd6a9bbe7c8 fc11928b4853d7152 fbd92a2cbd53371c6 f403260a6f5474e48 f' +
    'c10b014d2768b220 f401306097fb79380 fdfb6d6bbaadced5b f3aef62b8495c' +
    '3ac5 fbbb1074db66e7b69 f48d407fa08ee6eba fc000193ef733f3e0|f7647f7' +
    'b1aa690d8e',
    'dist|f393167dab80ee9d5 f3fa5c6bc9343dc04 fbfa0fcb857010810 f3b41a9' +
    '66adaa3dd7 f3f069dd70a6e6c57 fb9b08fe4b9f8279c fb9a240af5d972d34 f' +
    'bcc0aa9cc450e0fa fbe0095ef62199464 fb9b0b10cc18518db fbea74f4ada5c' +
    '9498 f3fb8467575ec374f f3f533f3a3f87c400 fb9aa9044f303a7d2 f3dd4f3' +
    '27dfe11a73 f3da0ab1f547c1c43 f3a85dbcb379018b8 f3aa099c107fcb993 f' +
    '3d338093ba7a9310 fbfa107d004952fcd f3f174710154dc74a fbf2b8464192a' +
    '599a f3ab8869faa2ef4b9 f3d27d77095a0e47b f3e4414210019531d f3e8f35' +
    '130ffe4766 fba796ad20df7e3b2 f3aa0b145a91e98e0 f3e56e20cef3c6d10 f' +
    'bd90cafa8779560c f3a3082c29ab45f54 f3bf6c32d629c693f fbf3e198bd464' +
    'f619 f3a855668a62c49de f3993562f2a8d27d3 fbe3315da74aea949 fb9bc37' +
    'f1f67f7855 fbb06dbd419775657 fbc8002e5429b53cd fba5e18a3bba880d6/f' +
    '3fa5c6bc9343dc04 fbfa0fcb857010810 f3b41a966adaa3dd7 f3f069dd70a6e' +
    '6c57 fb9b08fe4b9f8279c fb9a240af5d972d34 fbcc0aa9cc450e0fa fbe0095' +
    'ef62199464 fb9b0b10cc18518db fbea74f4ada5c9498 f3fb8467575ec374f f' +
    '3f533f3a3f87c400 fb9aa9044f303a7d2 f3dd4f327dfe11a73 f3da0ab1f547c' +
    '1c43 f3a85dbcb379018b8 f3aa099c107fcb993 f3d338093ba7a9310 fbfa107' +
    'd004952fcd f3f174710154dc74a fbf2b8464192a599a f3ab8869faa2ef4b9 f' +
    '3d27d77095a0e47b f3e4414210019531d f3e8f35130ffe4766 fba796ad20df7' +
    'e3b2 f3aa0b145a91e98e0 f3e56e20cef3c6d10 fbd90cafa8779560c f3a3082' +
    'c29ab45f54 f3bf6c32d629c693f fbf3e198bd464f619 f3a855668a62c49de f' +
    '3993562f2a8d27d3 fbe3315da74aea949 fb9bc37f1f67f7855 fbb06dbd41977' +
    '5657 fbc8002e5429b53cd fba5e18a3bba880d6 f393167dab80ee9d5|f3fc5a7' +
    'f7e73d661a',
    'sumprod|f393167dab80ee9d5 f3fa5c6bc9343dc04 fbfa0fcb857010810 f3b4' +
    '1a966adaa3dd7 f3f069dd70a6e6c57 fb9b08fe4b9f8279c fb9a240af5d972d3' +
    '4 fbcc0aa9cc450e0fa fbe0095ef62199464 fb9b0b10cc18518db fbea74f4ad' +
    'a5c9498 f3fb8467575ec374f f3f533f3a3f87c400 fb9aa9044f303a7d2 f3dd' +
    '4f327dfe11a73 f3da0ab1f547c1c43 f3a85dbcb379018b8 f3aa099c107fcb99' +
    '3 f3d338093ba7a9310 fbfa107d004952fcd f3f174710154dc74a fbf2b84641' +
    '92a599a f3ab8869faa2ef4b9 f3d27d77095a0e47b f3e4414210019531d f3e8' +
    'f35130ffe4766 fba796ad20df7e3b2 f3aa0b145a91e98e0 f3e56e20cef3c6d1' +
    '0 fbd90cafa8779560c f3a3082c29ab45f54 f3bf6c32d629c693f fbf3e198bd' +
    '464f619 f3a855668a62c49de f3993562f2a8d27d3 fbe3315da74aea949 fb9b' +
    'c37f1f67f7855 fbb06dbd419775657 fbc8002e5429b53cd fba5e18a3bba880d' +
    '6/f72451e2205437432 f401b76b07403b300 fc01225f4cfa3fcd0 f3dacbf2e2' +
    '97742fc fbaecb9fd7fe9a009 f3ffb32e06abae9c0 fc0363e60663e4ed2 fc12' +
    '41d97c583d219 fc000b6393508a320 f402853bd69d85dc8 fe9c9ec8fe2c1f2b' +
    'e fbe0b8669c17d6ab8 f3451da129e34eb98 ff647f7b1aa690d8e fbf506be85' +
    'dd44860 fbc2f10a503aa0a2f fa98a7b1137841c5e fc020ed48112df860 fc11' +
    'b4e7abc961a88 f412438a9a3d7bd62 f8002f5867ec28ba1 fbf498eb3b3e9667' +
    '1 f41163ea61f4f617c f41089dd2fb5e0bd8 fc03829952ec0ffa0 f9d0539691' +
    'ff02267 fc124ce52bd67cbe8 f40d4848b8d8f3ae0 fbe635b337eadf637 f402' +
    '914d6a9bbe7c8 fc11928b4853d7152 fbd92a2cbd53371c6 f403260a6f5474e4' +
    '8 fc10b014d2768b220 f401306097fb79380 fdfb6d6bbaadced5b f3aef62b84' +
    '95c3ac5 fbbb1074db66e7b69 f48d407fa08ee6eba fc000193ef733f3e0|f700' +
    '3e54e9e5167f0',
    'sumprod|f393167dab80ee9d5 f3fa5c6bc9343dc04 fbfa0fcb857010810 f3b4' +
    '1a966adaa3dd7 f3f069dd70a6e6c57 fb9b08fe4b9f8279c fb9a240af5d972d3' +
    '4 fbcc0aa9cc450e0fa fbe0095ef62199464 fb9b0b10cc18518db fbea74f4ad' +
    'a5c9498 f3fb8467575ec374f f3f533f3a3f87c400 fb9aa9044f303a7d2 f3dd' +
    '4f327dfe11a73 f3da0ab1f547c1c43 f3a85dbcb379018b8 f3aa099c107fcb99' +
    '3 f3d338093ba7a9310 fbfa107d004952fcd f3f174710154dc74a fbf2b84641' +
    '92a599a f3ab8869faa2ef4b9 f3d27d77095a0e47b f3e4414210019531d f3e8' +
    'f35130ffe4766 fba796ad20df7e3b2 f3aa0b145a91e98e0 f3e56e20cef3c6d1' +
    '0 fbd90cafa8779560c f3a3082c29ab45f54 f3bf6c32d629c693f fbf3e198bd' +
    '464f619 f3a855668a62c49de f3993562f2a8d27d3 fbe3315da74aea949 fb9b' +
    'c37f1f67f7855 fbb06dbd419775657 fbc8002e5429b53cd fba5e18a3bba880d' +
    '6/fba5e18a3bba880d6 fbc8002e5429b53cd fbb06dbd419775657 fb9bc37f1f' +
    '67f7855 fbe3315da74aea949 f3993562f2a8d27d3 f3a855668a62c49de fbf3' +
    'e198bd464f619 f3bf6c32d629c693f f3a3082c29ab45f54 fbd90cafa8779560' +
    'c f3e56e20cef3c6d10 f3aa0b145a91e98e0 fba796ad20df7e3b2 f3e8f35130' +
    'ffe4766 f3e4414210019531d f3d27d77095a0e47b f3ab8869faa2ef4b9 fbf2' +
    'b8464192a599a f3f174710154dc74a fbfa107d004952fcd f3d338093ba7a931' +
    '0 f3aa099c107fcb993 f3a85dbcb379018b8 f3da0ab1f547c1c43 f3dd4f327d' +
    'fe11a73 fb9aa9044f303a7d2 f3f533f3a3f87c400 f3fb8467575ec374f fbea' +
    '74f4ada5c9498 fb9b0b10cc18518db fbe0095ef62199464 fbcc0aa9cc450e0f' +
    'a fb9a240af5d972d34 fb9b08fe4b9f8279c f3f069dd70a6e6c57 f3b41a966a' +
    'daa3dd7 fbfa0fcb857010810 f3fa5c6bc9343dc04 f393167dab80ee9d5|fbed' +
    '8c287f0165d13',
    'sumprod|f393167dab80ee9d5 f3fa5c6bc9343dc04 fbfa0fcb857010810 f3b4' +
    '1a966adaa3dd7 f3f069dd70a6e6c57 fb9b08fe4b9f8279c fb9a240af5d972d3' +
    '4 fbcc0aa9cc450e0fa fbe0095ef62199464 fb9b0b10cc18518db fbea74f4ad' +
    'a5c9498 f3fb8467575ec374f f3f533f3a3f87c400 fb9aa9044f303a7d2 f3dd' +
    '4f327dfe11a73 f3da0ab1f547c1c43 f3a85dbcb379018b8 f3aa099c107fcb99' +
    '3 f3d338093ba7a9310 fbfa107d004952fcd f3f174710154dc74a fbf2b84641' +
    '92a599a f3ab8869faa2ef4b9 f3d27d77095a0e47b f3e4414210019531d f3e8' +
    'f35130ffe4766 fba796ad20df7e3b2 f3aa0b145a91e98e0 f3e56e20cef3c6d1' +
    '0 fbd90cafa8779560c f3a3082c29ab45f54 f3bf6c32d629c693f fbf3e198bd' +
    '464f619 f3a855668a62c49de f3993562f2a8d27d3 fbe3315da74aea949 fb9b' +
    'c37f1f67f7855 fbb06dbd419775657 fbc8002e5429b53cd fba5e18a3bba880d' +
    '6/fb93167dab80ee9d5 fbfa5c6bc9343dc04 f3fa0fcb857010810 fbb41a966a' +
    'daa3dd7 fbf069dd70a6e6c57 f39b08fe4b9f8279c f39a240af5d972d34 f3cc' +
    '0aa9cc450e0fa f3e0095ef62199464 f39b0b10cc18518db f3ea74f4ada5c949' +
    '8 fbfb8467575ec374f fbf533f3a3f87c400 f39aa9044f303a7d2 fbdd4f327d' +
    'fe11a73 fbda0ab1f547c1c43 fba85dbcb379018b8 fbaa099c107fcb993 fbd3' +
    '38093ba7a9310 f3fa107d004952fcd fbf174710154dc74a f3f2b8464192a599' +
    'a fbab8869faa2ef4b9 fbd27d77095a0e47b fbe4414210019531d fbe8f35130' +
    'ffe4766 f3a796ad20df7e3b2 fbaa0b145a91e98e0 fbe56e20cef3c6d10 f3d9' +
    '0cafa8779560c fba3082c29ab45f54 fbbf6c32d629c693f f3f3e198bd464f61' +
    '9 fba855668a62c49de fb993562f2a8d27d3 f3e3315da74aea949 f39bc37f1f' +
    '67f7855 f3b06dbd419775657 f3c8002e5429b53cd f3a5e18a3bba880d6|fbf8' +
    'aa4c74f903573',
    'hypots|f411def556ad74e94 f410044b35a8e68e0 fc12600c5b3965e02 f40f0' +
    '91118412ca10 f412bf0c74bfcdeaa fc10486ab4683a11c fc11e05dcc053169d' +
    ' fc122c779350df9ef f4124e8267f73012c f412e418de37636d6 f411d83a9cb' +
    'e52ed0 f4104d1a13fce6ca8 f412631f4f1dbfede fc112d97332d6669a fc11e' +
    '45b52049ef37 f4126fee115d84f80 f412e1979e9e99ab4 fc11d6bd110431834' +
    ' f40f3f77b584ea7b0 f40c5b61928352b80 f41159c221ba6b950 fc1185ab8fa' +
    '7a578c f410a6de922f4b698 f410580a1a36e4190 fc10ced0cf954ce08 f4122' +
    'c2e252f154ea fc1284273f8ae490e fc1261021c87fae30 fc12359f29188489b' +
    ' fc10585c86e56dbb0 fc0fd7c53345fe648 f412e35627436e752 f410eaf5e26' +
    '5a4fe0 fc122458ce094889c fc121ca830d80c6e8 f40e40cba1b7b4be0 fc129' +
    '021b49b13fc1 fc1123bcc04dc4c5c f412991c89f015136 f412e7112ee11c52e' +
    '|f414bc171de8a1c88',
    'fsum|f411def556ad74e94 f410044b35a8e68e0 fc12600c5b3965e02 f40f091' +
    '118412ca10 f412bf0c74bfcdeaa fc10486ab4683a11c fc11e05dcc053169d f' +
    'c122c779350df9ef f4124e8267f73012c f412e418de37636d6 f411d83a9cbe5' +
    '2ed0 f4104d1a13fce6ca8 f412631f4f1dbfede fc112d97332d6669a fc11e45' +
    'b52049ef37 f4126fee115d84f80 f412e1979e9e99ab4 fc11d6bd110431834 f' +
    '40f3f77b584ea7b0 f40c5b61928352b80 f41159c221ba6b950 fc1185ab8fa7a' +
    '578c f410a6de922f4b698 f410580a1a36e4190 fc10ced0cf954ce08 f4122c2' +
    'e252f154ea fc1284273f8ae490e fc1261021c87fae30 fc12359f29188489b f' +
    'c10585c86e56dbb0 fc0fd7c53345fe648 f412e35627436e752 f410eaf5e265a' +
    '4fe0 fc122458ce094889c fc121ca830d80c6e8 f40e40cba1b7b4be0 fc12902' +
    '1b49b13fc1 fc1123bcc04dc4c5c f412991c89f015136 f412e7112ee11c52e|f' +
    '41419d2dc2b7287c',
    'prod|f411def556ad74e94 f410044b35a8e68e0 fc12600c5b3965e02 f40f091' +
    '118412ca10 f412bf0c74bfcdeaa fc10486ab4683a11c fc11e05dcc053169d f' +
    'c122c779350df9ef f4124e8267f73012c f412e418de37636d6 f411d83a9cbe5' +
    '2ed0 f4104d1a13fce6ca8 f412631f4f1dbfede fc112d97332d6669a fc11e45' +
    'b52049ef37 f4126fee115d84f80 f412e1979e9e99ab4 fc11d6bd110431834 f' +
    '40f3f77b584ea7b0 f40c5b61928352b80 f41159c221ba6b950 fc1185ab8fa7a' +
    '578c f410a6de922f4b698 f410580a1a36e4190 fc10ced0cf954ce08 f4122c2' +
    'e252f154ea fc1284273f8ae490e fc1261021c87fae30 fc12359f29188489b f' +
    'c10585c86e56dbb0 fc0fd7c53345fe648 f412e35627436e752 f410eaf5e265a' +
    '4fe0 fc122458ce094889c fc121ca830d80c6e8 f40e40cba1b7b4be0 fc12902' +
    '1b49b13fc1 fc1123bcc04dc4c5c f412991c89f015136 f412e7112ee11c52e|f' +
    '6e0dca07f92d5708',
    'dist|f411def556ad74e94 f410044b35a8e68e0 fc12600c5b3965e02 f40f091' +
    '118412ca10 f412bf0c74bfcdeaa fc10486ab4683a11c fc11e05dcc053169d f' +
    'c122c779350df9ef f4124e8267f73012c f412e418de37636d6 f411d83a9cbe5' +
    '2ed0 f4104d1a13fce6ca8 f412631f4f1dbfede fc112d97332d6669a fc11e45' +
    'b52049ef37 f4126fee115d84f80 f412e1979e9e99ab4 fc11d6bd110431834 f' +
    '40f3f77b584ea7b0 f40c5b61928352b80 f41159c221ba6b950 fc1185ab8fa7a' +
    '578c f410a6de922f4b698 f410580a1a36e4190 fc10ced0cf954ce08 f4122c2' +
    'e252f154ea fc1284273f8ae490e fc1261021c87fae30 fc12359f29188489b f' +
    'c10585c86e56dbb0 fc0fd7c53345fe648 f412e35627436e752 f410eaf5e265a' +
    '4fe0 fc122458ce094889c fc121ca830d80c6e8 f40e40cba1b7b4be0 fc12902' +
    '1b49b13fc1 fc1123bcc04dc4c5c f412991c89f015136 f412e7112ee11c52e/f' +
    'c01b1c04d97d56d8 f3fe8113c8795b800 f403efa222554ba14 f389b6ba4b53e' +
    '6f5d fbd6d0d3e560ba552 fbb5c34f587f64d97 fc119e6fc4e2e9bda fc0315f' +
    'ee6f7a104a f9d726fe9bb1c45d9 f07c9c238a0267f38 fbfdc83972935be80 f' +
    '3d63e28fce25a84a f3950f04bfe5db22f fc11813b2a3f1794e f4003fc93256b' +
    '64c0 f3f00e0076c416ef4 f41267ea4862a44ac f3c296c9b74e25695 f4005e7' +
    '8ee846ae60 fc02b0737a80e0c9c fc0d5367ae1658740 fc0d62f428be28c80 f' +
    'c018abc98a8a2220 f6ffb247bf605d4d8 fc123ec7029c05cb8 f40058fb6d0da' +
    'fb00 f3d5a9677b0726fce fc040c6e68c72a399 f4022218776a215b8 f3f7dc9' +
    '6e837aca7e f40393ed9a0c37368 f18a37c88f3b0275b f4035ba002d3b1b36 f' +
    'f0a56d6b407a07a0 f411f2b879433dcc4 fc12453b908090e06 fbd0216667d24' +
    '6594 fbe7aa736048ae6ba f3576254c10fee03e ffeb72f2404ffa322|f7eb72f' +
    '2404ffa322',
    'dist|f411def556ad74e94 f410044b35a8e68e0 fc12600c5b3965e02 f40f091' +
    '118412ca10 f412bf0c74bfcdeaa fc10486ab4683a11c fc11e05dcc053169d f' +
    'c122c779350df9ef f4124e8267f73012c f412e418de37636d6 f411d83a9cbe5' +
    '2ed0 f4104d1a13fce6ca8 f412631f4f1dbfede fc112d97332d6669a fc11e45' +
    'b52049ef37 f4126fee115d84f80 f412e1979e9e99ab4 fc11d6bd110431834 f' +
    '40f3f77b584ea7b0 f40c5b61928352b80 f41159c221ba6b950 fc1185ab8fa7a' +
    '578c f410a6de922f4b698 f410580a1a36e4190 fc10ced0cf954ce08 f4122c2' +
    'e252f154ea fc1284273f8ae490e fc1261021c87fae30 fc12359f29188489b f' +
    'c10585c86e56dbb0 fc0fd7c53345fe648 f412e35627436e752 f410eaf5e265a' +
    '4fe0 fc122458ce094889c fc121ca830d80c6e8 f40e40cba1b7b4be0 fc12902' +
    '1b49b13fc1 fc1123bcc04dc4c5c f412991c89f015136 f412e7112ee11c52e/f' +
    '410044b35a8e68e0 fc12600c5b3965e02 f40f091118412ca10 f412bf0c74bfc' +
    'deaa fc10486ab4683a11c fc11e05dcc053169d fc122c779350df9ef f4124e8' +
    '267f73012c f412e418de37636d6 f411d83a9cbe52ed0 f4104d1a13fce6ca8 f' +
    '412631f4f1dbfede fc112d97332d6669a fc11e45b52049ef37 f4126fee115d8' +
    '4f80 f412e1979e9e99ab4 fc11d6bd110431834 f40f3f77b584ea7b0 f40c5b6' +
    '1928352b80 f41159c221ba6b950 fc1185ab8fa7a578c f410a6de922f4b698 f' +
    '410580a1a36e4190 fc10ced0cf954ce08 f4122c2e252f154ea fc1284273f8ae' +
    '490e fc1261021c87fae30 fc12359f29188489b fc10585c86e56dbb0 fc0fd7c' +
    '53345fe648 f412e35627436e752 f410eaf5e265a4fe0 fc122458ce094889c f' +
    'c121ca830d80c6e8 f40e40cba1b7b4be0 fc129021b49b13fc1 fc1123bcc04dc' +
    '4c5c f412991c89f015136 f412e7112ee11c52e f411def556ad74e94|f415165' +
    '9e4e3a8e7d',
    'sumprod|f411def556ad74e94 f410044b35a8e68e0 fc12600c5b3965e02 f40f' +
    '091118412ca10 f412bf0c74bfcdeaa fc10486ab4683a11c fc11e05dcc053169' +
    'd fc122c779350df9ef f4124e8267f73012c f412e418de37636d6 f411d83a9c' +
    'be52ed0 f4104d1a13fce6ca8 f412631f4f1dbfede fc112d97332d6669a fc11' +
    'e45b52049ef37 f4126fee115d84f80 f412e1979e9e99ab4 fc11d6bd11043183' +
    '4 f40f3f77b584ea7b0 f40c5b61928352b80 f41159c221ba6b950 fc1185ab8f' +
    'a7a578c f410a6de922f4b698 f410580a1a36e4190 fc10ced0cf954ce08 f412' +
    '2c2e252f154ea fc1284273f8ae490e fc1261021c87fae30 fc12359f29188489' +
    'b fc10585c86e56dbb0 fc0fd7c53345fe648 f412e35627436e752 f410eaf5e2' +
    '65a4fe0 fc122458ce094889c fc121ca830d80c6e8 f40e40cba1b7b4be0 fc12' +
    '9021b49b13fc1 fc1123bcc04dc4c5c f412991c89f015136 f412e7112ee11c52' +
    'e/fc01b1c04d97d56d8 f3fe8113c8795b800 f403efa222554ba14 f389b6ba4b' +
    '53e6f5d fbd6d0d3e560ba552 fbb5c34f587f64d97 fc119e6fc4e2e9bda fc03' +
    '15fee6f7a104a f9d726fe9bb1c45d9 f07c9c238a0267f38 fbfdc83972935be8' +
    '0 f3d63e28fce25a84a f3950f04bfe5db22f fc11813b2a3f1794e f4003fc932' +
    '56b64c0 f3f00e0076c416ef4 f41267ea4862a44ac f3c296c9b74e25695 f400' +
    '5e78ee846ae60 fc02b0737a80e0c9c fc0d5367ae1658740 fc0d62f428be28c8' +
    '0 fc018abc98a8a2220 f6ffb247bf605d4d8 fc123ec7029c05cb8 f40058fb6d' +
    '0dafb00 f3d5a9677b0726fce fc040c6e68c72a399 f4022218776a215b8 f3f7' +
    'dc96e837aca7e f40393ed9a0c37368 f18a37c88f3b0275b f4035ba002d3b1b3' +
    '6 ff0a56d6b407a07a0 f411f2b879433dcc4 fc12453b908090e06 fbd0216667' +
    'd246594 fbe7aa736048ae6ba f3576254c10fee03e ffeb72f2404ffa322|ffff' +
    '0000000000000',
    'sumprod|f411def556ad74e94 f410044b35a8e68e0 fc12600c5b3965e02 f40f' +
    '091118412ca10 f412bf0c74bfcdeaa fc10486ab4683a11c fc11e05dcc053169' +
    'd fc122c779350df9ef f4124e8267f73012c f412e418de37636d6 f411d83a9c' +
    'be52ed0 f4104d1a13fce6ca8 f412631f4f1dbfede fc112d97332d6669a fc11' +
    'e45b52049ef37 f4126fee115d84f80 f412e1979e9e99ab4 fc11d6bd11043183' +
    '4 f40f3f77b584ea7b0 f40c5b61928352b80 f41159c221ba6b950 fc1185ab8f' +
    'a7a578c f410a6de922f4b698 f410580a1a36e4190 fc10ced0cf954ce08 f412' +
    '2c2e252f154ea fc1284273f8ae490e fc1261021c87fae30 fc12359f29188489' +
    'b fc10585c86e56dbb0 fc0fd7c53345fe648 f412e35627436e752 f410eaf5e2' +
    '65a4fe0 fc122458ce094889c fc121ca830d80c6e8 f40e40cba1b7b4be0 fc12' +
    '9021b49b13fc1 fc1123bcc04dc4c5c f412991c89f015136 f412e7112ee11c52' +
    'e/f412e7112ee11c52e f412991c89f015136 fc1123bcc04dc4c5c fc129021b4' +
    '9b13fc1 f40e40cba1b7b4be0 fc121ca830d80c6e8 fc122458ce094889c f410' +
    'eaf5e265a4fe0 f412e35627436e752 fc0fd7c53345fe648 fc10585c86e56dbb' +
    '0 fc12359f29188489b fc1261021c87fae30 fc1284273f8ae490e f4122c2e25' +
    '2f154ea fc10ced0cf954ce08 f410580a1a36e4190 f410a6de922f4b698 fc11' +
    '85ab8fa7a578c f41159c221ba6b950 f40c5b61928352b80 f40f3f77b584ea7b' +
    '0 fc11d6bd110431834 f412e1979e9e99ab4 f4126fee115d84f80 fc11e45b52' +
    '049ef37 fc112d97332d6669a f412631f4f1dbfede f4104d1a13fce6ca8 f411' +
    'd83a9cbe52ed0 f412e418de37636d6 f4124e8267f73012c fc122c779350df9e' +
    'f fc11e05dcc053169d fc10486ab4683a11c f412bf0c74bfcdeaa f40f091118' +
    '412ca10 fc12600c5b3965e02 f410044b35a8e68e0 f411def556ad74e94|f427' +
    '3bba9b11027a3',
    'sumprod|f411def556ad74e94 f410044b35a8e68e0 fc12600c5b3965e02 f40f' +
    '091118412ca10 f412bf0c74bfcdeaa fc10486ab4683a11c fc11e05dcc053169' +
    'd fc122c779350df9ef f4124e8267f73012c f412e418de37636d6 f411d83a9c' +
    'be52ed0 f4104d1a13fce6ca8 f412631f4f1dbfede fc112d97332d6669a fc11' +
    'e45b52049ef37 f4126fee115d84f80 f412e1979e9e99ab4 fc11d6bd11043183' +
    '4 f40f3f77b584ea7b0 f40c5b61928352b80 f41159c221ba6b950 fc1185ab8f' +
    'a7a578c f410a6de922f4b698 f410580a1a36e4190 fc10ced0cf954ce08 f412' +
    '2c2e252f154ea fc1284273f8ae490e fc1261021c87fae30 fc12359f29188489' +
    'b fc10585c86e56dbb0 fc0fd7c53345fe648 f412e35627436e752 f410eaf5e2' +
    '65a4fe0 fc122458ce094889c fc121ca830d80c6e8 f40e40cba1b7b4be0 fc12' +
    '9021b49b13fc1 fc1123bcc04dc4c5c f412991c89f015136 f412e7112ee11c52' +
    'e/fc11def556ad74e94 fc10044b35a8e68e0 f412600c5b3965e02 fc0f091118' +
    '412ca10 fc12bf0c74bfcdeaa f410486ab4683a11c f411e05dcc053169d f412' +
    '2c779350df9ef fc124e8267f73012c fc12e418de37636d6 fc11d83a9cbe52ed' +
    '0 fc104d1a13fce6ca8 fc12631f4f1dbfede f4112d97332d6669a f411e45b52' +
    '049ef37 fc126fee115d84f80 fc12e1979e9e99ab4 f411d6bd110431834 fc0f' +
    '3f77b584ea7b0 fc0c5b61928352b80 fc1159c221ba6b950 f41185ab8fa7a578' +
    'c fc10a6de922f4b698 fc10580a1a36e4190 f410ced0cf954ce08 fc122c2e25' +
    '2f154ea f41284273f8ae490e f41261021c87fae30 f412359f29188489b f410' +
    '585c86e56dbb0 f40fd7c53345fe648 fc12e35627436e752 fc10eaf5e265a4fe' +
    '0 f4122458ce094889c f4121ca830d80c6e8 fc0e40cba1b7b4be0 f4129021b4' +
    '9b13fc1 f41123bcc04dc4c5c fc12991c89f015136 fc12e7112ee11c52e|fc2a' +
    '813018eaaa3d8',
    'hypots|fc1106d085defc8bc fc125ee979a192a3d f4125192dba7eaffe f410e' +
    'a4648f3c9680 f41124e7b840418a8 fc12b3e1efb5c1f4c f410368108e3130d8' +
    ' fc1279f779b6988d0 fc116968e72580364 fc0fe366dbfad23c0 fc1295e64d1' +
    '32ed67 fc12197e3b3dd3cd2 fc118c146b8d06f0e fc123472d9bf01870 f411b' +
    'f57de34fa9a0 fc0fa4544ed45aa28 fc12b2ad300da621f f4128726417f21910' +
    ' f412869814d6de12a f4119f8f597ad9fec fc127c72e3c29b7bf f411056fc4c' +
    'fd894c fc124f32fa0225f6a f412a0358de9953d8 fc12167fc626134da fc11b' +
    '5c843efe1eec f411bbf3ff45af6a0 f41212d4923320150 f41228da540ea176c' +
    ' fc111c1c9483ebf18 fc12571ada24d6a42 f412d322174e5fd9c f40c29464b7' +
    '3a5180 f412e2207361df716 f411ad76ae56234e4 f4120193aa00024fe f4102' +
    'f750eb38cc18 fc111c088f2015b9c fc0f23e32829f7480 fc1122c3e863ab5ac' +
    '|f414bd1e52c6c834d',
    'fsum|fc1106d085defc8bc fc125ee979a192a3d f4125192dba7eaffe f410ea4' +
    '648f3c9680 f41124e7b840418a8 fc12b3e1efb5c1f4c f410368108e3130d8 f' +
    'c1279f779b6988d0 fc116968e72580364 fc0fe366dbfad23c0 fc1295e64d132' +
    'ed67 fc12197e3b3dd3cd2 fc118c146b8d06f0e fc123472d9bf01870 f411bf5' +
    '7de34fa9a0 fc0fa4544ed45aa28 fc12b2ad300da621f f4128726417f21910 f' +
    '412869814d6de12a f4119f8f597ad9fec fc127c72e3c29b7bf f411056fc4cfd' +
    '894c fc124f32fa0225f6a f412a0358de9953d8 fc12167fc626134da fc11b5c' +
    '843efe1eec f411bbf3ff45af6a0 f41212d4923320150 f41228da540ea176c f' +
    'c111c1c9483ebf18 fc12571ada24d6a42 f412d322174e5fd9c f40c29464b73a' +
    '5180 f412e2207361df716 f411ad76ae56234e4 f4120193aa00024fe f4102f7' +
    '50eb38cc18 fc111c088f2015b9c fc0f23e32829f7480 fc1122c3e863ab5ac|f' +
    'c12f4669487240d0',
    'prod|fc1106d085defc8bc fc125ee979a192a3d f4125192dba7eaffe f410ea4' +
    '648f3c9680 f41124e7b840418a8 fc12b3e1efb5c1f4c f410368108e3130d8 f' +
    'c1279f779b6988d0 fc116968e72580364 fc0fe366dbfad23c0 fc1295e64d132' +
    'ed67 fc12197e3b3dd3cd2 fc118c146b8d06f0e fc123472d9bf01870 f411bf5' +
    '7de34fa9a0 fc0fa4544ed45aa28 fc12b2ad300da621f f4128726417f21910 f' +
    '412869814d6de12a f4119f8f597ad9fec fc127c72e3c29b7bf f411056fc4cfd' +
    '894c fc124f32fa0225f6a f412a0358de9953d8 fc12167fc626134da fc11b5c' +
    '843efe1eec f411bbf3ff45af6a0 f41212d4923320150 f41228da540ea176c f' +
    'c111c1c9483ebf18 fc12571ada24d6a42 f412d322174e5fd9c f40c29464b73a' +
    '5180 f412e2207361df716 f411ad76ae56234e4 f4120193aa00024fe f4102f7' +
    '50eb38cc18 fc111c088f2015b9c fc0f23e32829f7480 fc1122c3e863ab5ac|f' +
    'ee7ac38cb91a736e',
    'dist|fc1106d085defc8bc fc125ee979a192a3d f4125192dba7eaffe f410ea4' +
    '648f3c9680 f41124e7b840418a8 fc12b3e1efb5c1f4c f410368108e3130d8 f' +
    'c1279f779b6988d0 fc116968e72580364 fc0fe366dbfad23c0 fc1295e64d132' +
    'ed67 fc12197e3b3dd3cd2 fc118c146b8d06f0e fc123472d9bf01870 f411bf5' +
    '7de34fa9a0 fc0fa4544ed45aa28 fc12b2ad300da621f f4128726417f21910 f' +
    '412869814d6de12a f4119f8f597ad9fec fc127c72e3c29b7bf f411056fc4cfd' +
    '894c fc124f32fa0225f6a f412a0358de9953d8 fc12167fc626134da fc11b5c' +
    '843efe1eec f411bbf3ff45af6a0 f41212d4923320150 f41228da540ea176c f' +
    'c111c1c9483ebf18 fc12571ada24d6a42 f412d322174e5fd9c f40c29464b73a' +
    '5180 f412e2207361df716 f411ad76ae56234e4 f4120193aa00024fe f4102f7' +
    '50eb38cc18 fc111c088f2015b9c fc0f23e32829f7480 fc1122c3e863ab5ac/f' +
    '412dea93e888f208 fe76786536772a1be f3aa66f1d3b4be16a f4110769d1a72' +
    '6604 fff442e4549a1de7a f4039291a05fb1f9c fc12abaac63265d3f f402ee8' +
    'a783c365e4 fc020aa6d5ec52760 f3ffc7d1d94f3dec0 fbdd3bde2db878ac8 f' +
    '3f40f73311190cdf f4041979e8d4c4e56 fba18bdd1625e5082 f3fff8aa8e9a9' +
    '4c20 fcd8ccf22dcae3704 f3feb2dac1e959e80 fc0321353192958e4 f4933de' +
    '43d73b60bd f4032ddbdee26f248 f403f301aa41a3ddc f401ff634589935d0 f' +
    '84d3b14507659178 f7b2ca6021bc3a4e5 fc041542d0ec3a040 fc024b64e56f1' +
    'd680 f402cbacf68ba0dc4 f4002130a528634a0 fc02fb4473e738af4 f4040c4' +
    'a5c391745a f4022bcd2b0d09604 fb9b42677b68c79b4 f3beabba7cf304843 f' +
    '411e3c557ff5be04 fbff3d56b1dc46fc0 fbf16d159324dcd71 f40424de05f83' +
    'b086 f401708266ded9888 fc11ea971ed8541d8 f403cef341b5d8570|f7f442e' +
    '4549a1de7a',
    'dist|fc1106d085defc8bc fc125ee979a192a3d f4125192dba7eaffe f410ea4' +
    '648f3c9680 f41124e7b840418a8 fc12b3e1efb5c1f4c f410368108e3130d8 f' +
    'c1279f779b6988d0 fc116968e72580364 fc0fe366dbfad23c0 fc1295e64d132' +
    'ed67 fc12197e3b3dd3cd2 fc118c146b8d06f0e fc123472d9bf01870 f411bf5' +
    '7de34fa9a0 fc0fa4544ed45aa28 fc12b2ad300da621f f4128726417f21910 f' +
    '412869814d6de12a f4119f8f597ad9fec fc127c72e3c29b7bf f411056fc4cfd' +
    '894c fc124f32fa0225f6a f412a0358de9953d8 fc12167fc626134da fc11b5c' +
    '843efe1eec f411bbf3ff45af6a0 f41212d4923320150 f41228da540ea176c f' +
    'c111c1c9483ebf18 fc12571ada24d6a42 f412d322174e5fd9c f40c29464b73a' +
    '5180 f412e2207361df716 f411ad76ae56234e4 f4120193aa00024fe f4102f7' +
    '50eb38cc18 fc111c088f2015b9c fc0f23e32829f7480 fc1122c3e863ab5ac/f' +
    'c125ee979a192a3d f4125192dba7eaffe f410ea4648f3c9680 f41124e7b8404' +
    '18a8 fc12b3e1efb5c1f4c f410368108e3130d8 fc1279f779b6988d0 fc11696' +
    '8e72580364 fc0fe366dbfad23c0 fc1295e64d132ed67 fc12197e3b3dd3cd2 f' +
    'c118c146b8d06f0e fc123472d9bf01870 f411bf57de34fa9a0 fc0fa4544ed45' +
    'aa28 fc12b2ad300da621f f4128726417f21910 f412869814d6de12a f4119f8' +
    'f597ad9fec fc127c72e3c29b7bf f411056fc4cfd894c fc124f32fa0225f6a f' +
    '412a0358de9953d8 fc12167fc626134da fc11b5c843efe1eec f411bbf3ff45a' +
    'f6a0 f41212d4923320150 f41228da540ea176c fc111c1c9483ebf18 fc12571' +
    'ada24d6a42 f412d322174e5fd9c f40c29464b73a5180 f412e2207361df716 f' +
    '411ad76ae56234e4 f4120193aa00024fe f4102f750eb38cc18 fc111c088f201' +
    '5b9c fc0f23e32829f7480 fc1122c3e863ab5ac fc1106d085defc8bc|f4153bf' +
    '3e5f21add6',
    'sumprod|fc1106d085defc8bc fc125ee979a192a3d f4125192dba7eaffe f410' +
    'ea4648f3c9680 f41124e7b840418a8 fc12b3e1efb5c1f4c f410368108e3130d' +
    '8 fc1279f779b6988d0 fc116968e72580364 fc0fe366dbfad23c0 fc1295e64d' +
    '132ed67 fc12197e3b3dd3cd2 fc118c146b8d06f0e fc123472d9bf01870 f411' +
    'bf57de34fa9a0 fc0fa4544ed45aa28 fc12b2ad300da621f f4128726417f2191' +
    '0 f412869814d6de12a f4119f8f597ad9fec fc127c72e3c29b7bf f411056fc4' +
    'cfd894c fc124f32fa0225f6a f412a0358de9953d8 fc12167fc626134da fc11' +
    'b5c843efe1eec f411bbf3ff45af6a0 f41212d4923320150 f41228da540ea176' +
    'c fc111c1c9483ebf18 fc12571ada24d6a42 f412d322174e5fd9c f40c29464b' +
    '73a5180 f412e2207361df716 f411ad76ae56234e4 f4120193aa00024fe f410' +
    '2f750eb38cc18 fc111c088f2015b9c fc0f23e32829f7480 fc1122c3e863ab5a' +
    'c/f412dea93e888f208 fe76786536772a1be f3aa66f1d3b4be16a f4110769d1' +
    'a726604 fff442e4549a1de7a f4039291a05fb1f9c fc12abaac63265d3f f402' +
    'ee8a783c365e4 fc020aa6d5ec52760 f3ffc7d1d94f3dec0 fbdd3bde2db878ac' +
    '8 f3f40f73311190cdf f4041979e8d4c4e56 fba18bdd1625e5082 f3fff8aa8e' +
    '9a94c20 fcd8ccf22dcae3704 f3feb2dac1e959e80 fc0321353192958e4 f493' +
    '3de43d73b60bd f4032ddbdee26f248 f403f301aa41a3ddc f401ff634589935d' +
    '0 f84d3b14507659178 f7b2ca6021bc3a4e5 fc041542d0ec3a040 fc024b64e5' +
    '6f1d680 f402cbacf68ba0dc4 f4002130a528634a0 fc02fb4473e738af4 f404' +
    '0c4a5c391745a f4022bcd2b0d09604 fb9b42677b68c79b4 f3beabba7cf30484' +
    '3 f411e3c557ff5be04 fbff3d56b1dc46fc0 fbf16d159324dcd71 f40424de05' +
    'f83b086 f401708266ded9888 fc11ea971ed8541d8 f403cef341b5d8570|ffff' +
    '0000000000000',
    'sumprod|fc1106d085defc8bc fc125ee979a192a3d f4125192dba7eaffe f410' +
    'ea4648f3c9680 f41124e7b840418a8 fc12b3e1efb5c1f4c f410368108e3130d' +
    '8 fc1279f779b6988d0 fc116968e72580364 fc0fe366dbfad23c0 fc1295e64d' +
    '132ed67 fc12197e3b3dd3cd2 fc118c146b8d06f0e fc123472d9bf01870 f411' +
    'bf57de34fa9a0 fc0fa4544ed45aa28 fc12b2ad300da621f f4128726417f2191' +
    '0 f412869814d6de12a f4119f8f597ad9fec fc127c72e3c29b7bf f411056fc4' +
    'cfd894c fc124f32fa0225f6a f412a0358de9953d8 fc12167fc626134da fc11' +
    'b5c843efe1eec f411bbf3ff45af6a0 f41212d4923320150 f41228da540ea176' +
    'c fc111c1c9483ebf18 fc12571ada24d6a42 f412d322174e5fd9c f40c29464b' +
    '73a5180 f412e2207361df716 f411ad76ae56234e4 f4120193aa00024fe f410' +
    '2f750eb38cc18 fc111c088f2015b9c fc0f23e32829f7480 fc1122c3e863ab5a' +
    'c/fc1122c3e863ab5ac fc0f23e32829f7480 fc111c088f2015b9c f4102f750e' +
    'b38cc18 f4120193aa00024fe f411ad76ae56234e4 f412e2207361df716 f40c' +
    '29464b73a5180 f412d322174e5fd9c fc12571ada24d6a42 fc111c1c9483ebf1' +
    '8 f41228da540ea176c f41212d4923320150 f411bbf3ff45af6a0 fc11b5c843' +
    'efe1eec fc12167fc626134da f412a0358de9953d8 fc124f32fa0225f6a f411' +
    '056fc4cfd894c fc127c72e3c29b7bf f4119f8f597ad9fec f412869814d6de12' +
    'a f4128726417f21910 fc12b2ad300da621f fc0fa4544ed45aa28 f411bf57de' +
    '34fa9a0 fc123472d9bf01870 fc118c146b8d06f0e fc12197e3b3dd3cd2 fc12' +
    '95e64d132ed67 fc0fe366dbfad23c0 fc116968e72580364 fc1279f779b6988d' +
    '0 f410368108e3130d8 fc12b3e1efb5c1f4c f41124e7b840418a8 f410ea4648' +
    'f3c9680 f4125192dba7eaffe fc125ee979a192a3d fc1106d085defc8bc|fc29' +
    '2bb0d2d6ac71d',
    'sumprod|fc1106d085defc8bc fc125ee979a192a3d f4125192dba7eaffe f410' +
    'ea4648f3c9680 f41124e7b840418a8 fc12b3e1efb5c1f4c f410368108e3130d' +
    '8 fc1279f779b6988d0 fc116968e72580364 fc0fe366dbfad23c0 fc1295e64d' +
    '132ed67 fc12197e3b3dd3cd2 fc118c146b8d06f0e fc123472d9bf01870 f411' +
    'bf57de34fa9a0 fc0fa4544ed45aa28 fc12b2ad300da621f f4128726417f2191' +
    '0 f412869814d6de12a f4119f8f597ad9fec fc127c72e3c29b7bf f411056fc4' +
    'cfd894c fc124f32fa0225f6a f412a0358de9953d8 fc12167fc626134da fc11' +
    'b5c843efe1eec f411bbf3ff45af6a0 f41212d4923320150 f41228da540ea176' +
    'c fc111c1c9483ebf18 fc12571ada24d6a42 f412d322174e5fd9c f40c29464b' +
    '73a5180 f412e2207361df716 f411ad76ae56234e4 f4120193aa00024fe f410' +
    '2f750eb38cc18 fc111c088f2015b9c fc0f23e32829f7480 fc1122c3e863ab5a' +
    'c/f41106d085defc8bc f4125ee979a192a3d fc125192dba7eaffe fc10ea4648' +
    'f3c9680 fc1124e7b840418a8 f412b3e1efb5c1f4c fc10368108e3130d8 f412' +
    '79f779b6988d0 f4116968e72580364 f40fe366dbfad23c0 f41295e64d132ed6' +
    '7 f412197e3b3dd3cd2 f4118c146b8d06f0e f4123472d9bf01870 fc11bf57de' +
    '34fa9a0 f40fa4544ed45aa28 f412b2ad300da621f fc128726417f21910 fc12' +
    '869814d6de12a fc119f8f597ad9fec f4127c72e3c29b7bf fc11056fc4cfd894' +
    'c f4124f32fa0225f6a fc12a0358de9953d8 f412167fc626134da f411b5c843' +
    'efe1eec fc11bbf3ff45af6a0 fc1212d4923320150 fc1228da540ea176c f411' +
    '1c1c9483ebf18 f412571ada24d6a42 fc12d322174e5fd9c fc0c29464b73a518' +
    '0 fc12e2207361df716 fc11ad76ae56234e4 fc120193aa00024fe fc102f750e' +
    'b38cc18 f4111c088f2015b9c f40f23e32829f7480 f41122c3e863ab5ac|fc2a' +
    '82f937af4ab14',
    'hypots|f4115c7c31ad74504 fc11050b2a36e02f2 fc0d40cbf2e743ae0 fc11b' +
    '15f0e61db292 fc10c647b156e1a90 fc12402cb6be01dee fc10a0c3f0de76a70' +
    ' fc1184d30b92f55b4 fc128a60224d29d80 f4122222ddc273224 f41207f1eee' +
    '4a061e f412234863a3b99cc f412c0b751279371a fc10ac0d919469318 fc11f' +
    '42481fecc4fa fc11955d55bd1d5b6 f411857692d545a7c f412e1b0c4147a5f4' +
    ' fc12da88bd6dfbc2a fc12a6417cb441154 fc1263a5d2544456e fc120a366d4' +
    '853c1a f41141e70351a6ea8 f411b388ea928f2bc f41149ed623b80ad4 f4121' +
    '2d5b10d30470 fc1089c3e5910604c f412ae4dcc1c9502e f40d7407ddb633f60' +
    ' f411d07e674c48c34 f40ef38b930508b40 fc1266f895c469d5a f4119a0eb0a' +
    '32cf14 fc122bc011e7c6062 f40faa01cfd291250 fc12c5599b705ed5e fc120' +
    '2be046bcc2b0 f41174524448ee940 f41249b7868d7cd58 fc11ed84d2ba3e628' +
    '|f414b1762d8f56607',
    'fsum|f4115c7c31ad74504 fc11050b2a36e02f2 fc0d40cbf2e743ae0 fc11b15' +
    'f0e61db292 fc10c647b156e1a90 fc12402cb6be01dee fc10a0c3f0de76a70 f' +
    'c1184d30b92f55b4 fc128a60224d29d80 f4122222ddc273224 f41207f1eee4a' +
    '061e f412234863a3b99cc f412c0b751279371a fc10ac0d919469318 fc11f42' +
    '481fecc4fa fc11955d55bd1d5b6 f411857692d545a7c f412e1b0c4147a5f4 f' +
    'c12da88bd6dfbc2a fc12a6417cb441154 fc1263a5d2544456e fc120a366d485' +
    '3c1a f41141e70351a6ea8 f411b388ea928f2bc f41149ed623b80ad4 f41212d' +
    '5b10d30470 fc1089c3e5910604c f412ae4dcc1c9502e f40d7407ddb633f60 f' +
    '411d07e674c48c34 f40ef38b930508b40 fc1266f895c469d5a f4119a0eb0a32' +
    'cf14 fc122bc011e7c6062 f40faa01cfd291250 fc12c5599b705ed5e fc1202b' +
    'e046bcc2b0 f41174524448ee940 f41249b7868d7cd58 fc11ed84d2ba3e628|f' +
    'c13a1c901e6ac006',
    'prod|f4115c7c31ad74504 fc11050b2a36e02f2 fc0d40cbf2e743ae0 fc11b15' +
    'f0e61db292 fc10c647b156e1a90 fc12402cb6be01dee fc10a0c3f0de76a70 f' +
    'c1184d30b92f55b4 fc128a60224d29d80 f4122222ddc273224 f41207f1eee4a' +
    '061e f412234863a3b99cc f412c0b751279371a fc10ac0d919469318 fc11f42' +
    '481fecc4fa fc11955d55bd1d5b6 f411857692d545a7c f412e1b0c4147a5f4 f' +
    'c12da88bd6dfbc2a fc12a6417cb441154 fc1263a5d2544456e fc120a366d485' +
    '3c1a f41141e70351a6ea8 f411b388ea928f2bc f41149ed623b80ad4 f41212d' +
    '5b10d30470 fc1089c3e5910604c f412ae4dcc1c9502e f40d7407ddb633f60 f' +
    '411d07e674c48c34 f40ef38b930508b40 fc1266f895c469d5a f4119a0eb0a32' +
    'cf14 fc122bc011e7c6062 f40faa01cfd291250 fc12c5599b705ed5e fc1202b' +
    'e046bcc2b0 f41174524448ee940 f41249b7868d7cd58 fc11ed84d2ba3e628|f' +
    'ee601f1f147d2faf',
    'dist|f4115c7c31ad74504 fc11050b2a36e02f2 fc0d40cbf2e743ae0 fc11b15' +
    'f0e61db292 fc10c647b156e1a90 fc12402cb6be01dee fc10a0c3f0de76a70 f' +
    'c1184d30b92f55b4 fc128a60224d29d80 f4122222ddc273224 f41207f1eee4a' +
    '061e f412234863a3b99cc f412c0b751279371a fc10ac0d919469318 fc11f42' +
    '481fecc4fa fc11955d55bd1d5b6 f411857692d545a7c f412e1b0c4147a5f4 f' +
    'c12da88bd6dfbc2a fc12a6417cb441154 fc1263a5d2544456e fc120a366d485' +
    '3c1a f41141e70351a6ea8 f411b388ea928f2bc f41149ed623b80ad4 f41212d' +
    '5b10d30470 fc1089c3e5910604c f412ae4dcc1c9502e f40d7407ddb633f60 f' +
    '411d07e674c48c34 f40ef38b930508b40 fc1266f895c469d5a f4119a0eb0a32' +
    'cf14 fc122bc011e7c6062 f40faa01cfd291250 fc12c5599b705ed5e fc1202b' +
    'e046bcc2b0 f41174524448ee940 f41249b7868d7cd58 fc11ed84d2ba3e628/f' +
    '402b6159a29b5848 f3cc5e3014a2b52ed faf142f8e30605ca6 f40f4ca7f588d' +
    '6af0 f40f28887d56110d0 fb971fa7527db61a0 fd787f6d3897e4d44 f403783' +
    '2aceca9766 f72e2a4ece4c6c589 f412d8b9a11081eb6 f3abd4e8e9235ca11 f' +
    'bbfd3813bacef81c f39a6be4a826fae25 f4128ae02e57ec02c fbeb06ab2b33d' +
    '4c63 fc11e203162a4a816 f73428004fc3b1136 f39659e0613e44254 fa53a02' +
    '2fb2bf1b3d f40e8b436a6d7fa00 fc01fe811ab03fca0 fc03a717dd738a1e0 f' +
    '6c07fbd47a4e0ed4 fc1268cd8666acffc f40304d3708e10f60 f5675ea6021d7' +
    'd88a fc024d34846ce7ff8 f81e0978413b30f26 fbbfcbc551bb269db fba1643' +
    '0df1b3bf4f f4124509e18f534de fc026269ca9d5a0d0 fc04156e05ec712f2 f' +
    '412b1d9d9e96a07c f410b40e04071a6f8 f4038d5149a6aa590 f4038962886ff' +
    '82e4 fc026d3b8e2b0fc72 f4021439aab6820c0 f402733e2a9974ca4|f734280' +
    '9b4acbe083',
    'dist|f4115c7c31ad74504 fc11050b2a36e02f2 fc0d40cbf2e743ae0 fc11b15' +
    'f0e61db292 fc10c647b156e1a90 fc12402cb6be01dee fc10a0c3f0de76a70 f' +
    'c1184d30b92f55b4 fc128a60224d29d80 f4122222ddc273224 f41207f1eee4a' +
    '061e f412234863a3b99cc f412c0b751279371a fc10ac0d919469318 fc11f42' +
    '481fecc4fa fc11955d55bd1d5b6 f411857692d545a7c f412e1b0c4147a5f4 f' +
    'c12da88bd6dfbc2a fc12a6417cb441154 fc1263a5d2544456e fc120a366d485' +
    '3c1a f41141e70351a6ea8 f411b388ea928f2bc f41149ed623b80ad4 f41212d' +
    '5b10d30470 fc1089c3e5910604c f412ae4dcc1c9502e f40d7407ddb633f60 f' +
    '411d07e674c48c34 f40ef38b930508b40 fc1266f895c469d5a f4119a0eb0a32' +
    'cf14 fc122bc011e7c6062 f40faa01cfd291250 fc12c5599b705ed5e fc1202b' +
    'e046bcc2b0 f41174524448ee940 f41249b7868d7cd58 fc11ed84d2ba3e628/f' +
    'c11050b2a36e02f2 fc0d40cbf2e743ae0 fc11b15f0e61db292 fc10c647b156e' +
    '1a90 fc12402cb6be01dee fc10a0c3f0de76a70 fc1184d30b92f55b4 fc128a6' +
    '0224d29d80 f4122222ddc273224 f41207f1eee4a061e f412234863a3b99cc f' +
    '412c0b751279371a fc10ac0d919469318 fc11f42481fecc4fa fc11955d55bd1' +
    'd5b6 f411857692d545a7c f412e1b0c4147a5f4 fc12da88bd6dfbc2a fc12a64' +
    '17cb441154 fc1263a5d2544456e fc120a366d4853c1a f41141e70351a6ea8 f' +
    '411b388ea928f2bc f41149ed623b80ad4 f41212d5b10d30470 fc1089c3e5910' +
    '604c f412ae4dcc1c9502e f40d7407ddb633f60 f411d07e674c48c34 f40ef38' +
    'b930508b40 fc1266f895c469d5a f4119a0eb0a32cf14 fc122bc011e7c6062 f' +
    '40faa01cfd291250 fc12c5599b705ed5e fc1202be046bcc2b0 f41174524448e' +
    'e940 f41249b7868d7cd58 fc11ed84d2ba3e628 f4115c7c31ad74504|f41518e' +
    'b1a3b4d35a',
    'sumprod|f4115c7c31ad74504 fc11050b2a36e02f2 fc0d40cbf2e743ae0 fc11' +
    'b15f0e61db292 fc10c647b156e1a90 fc12402cb6be01dee fc10a0c3f0de76a7' +
    '0 fc1184d30b92f55b4 fc128a60224d29d80 f4122222ddc273224 f41207f1ee' +
    'e4a061e f412234863a3b99cc f412c0b751279371a fc10ac0d919469318 fc11' +
    'f42481fecc4fa fc11955d55bd1d5b6 f411857692d545a7c f412e1b0c4147a5f' +
    '4 fc12da88bd6dfbc2a fc12a6417cb441154 fc1263a5d2544456e fc120a366d' +
    '4853c1a f41141e70351a6ea8 f411b388ea928f2bc f41149ed623b80ad4 f412' +
    '12d5b10d30470 fc1089c3e5910604c f412ae4dcc1c9502e f40d7407ddb633f6' +
    '0 f411d07e674c48c34 f40ef38b930508b40 fc1266f895c469d5a f4119a0eb0' +
    'a32cf14 fc122bc011e7c6062 f40faa01cfd291250 fc12c5599b705ed5e fc12' +
    '02be046bcc2b0 f41174524448ee940 f41249b7868d7cd58 fc11ed84d2ba3e62' +
    '8/f402b6159a29b5848 f3cc5e3014a2b52ed faf142f8e30605ca6 f40f4ca7f5' +
    '88d6af0 f40f28887d56110d0 fb971fa7527db61a0 fd787f6d3897e4d44 f403' +
    '7832aceca9766 f72e2a4ece4c6c589 f412d8b9a11081eb6 f3abd4e8e9235ca1' +
    '1 fbbfd3813bacef81c f39a6be4a826fae25 f4128ae02e57ec02c fbeb06ab2b' +
    '33d4c63 fc11e203162a4a816 f73428004fc3b1136 f39659e0613e44254 fa53' +
    'a022fb2bf1b3d f40e8b436a6d7fa00 fc01fe811ab03fca0 fc03a717dd738a1e' +
    '0 f6c07fbd47a4e0ed4 fc1268cd8666acffc f40304d3708e10f60 f5675ea602' +
    '1d7d88a fc024d34846ce7ff8 f81e0978413b30f26 fbbfcbc551bb269db fba1' +
    '6430df1b3bf4f f4124509e18f534de fc026269ca9d5a0d0 fc04156e05ec712f' +
    '2 f412b1d9d9e96a07c f410b40e04071a6f8 f4038d5149a6aa590 f403896288' +
    '6ff82e4 fc026d3b8e2b0fc72 f4021439aab6820c0 f402733e2a9974ca4|f746' +
    'b3f528a7aba5f',
    'sumprod|f4115c7c31ad74504 fc11050b2a36e02f2 fc0d40cbf2e743ae0 fc11' +
    'b15f0e61db292 fc10c647b156e1a90 fc12402cb6be01dee fc10a0c3f0de76a7' +
    '0 fc1184d30b92f55b4 fc128a60224d29d80 f4122222ddc273224 f41207f1ee' +
    'e4a061e f412234863a3b99cc f412c0b751279371a fc10ac0d919469318 fc11' +
    'f42481fecc4fa fc11955d55bd1d5b6 f411857692d545a7c f412e1b0c4147a5f' +
    '4 fc12da88bd6dfbc2a fc12a6417cb441154 fc1263a5d2544456e fc120a366d' +
    '4853c1a f41141e70351a6ea8 f411b388ea928f2bc f41149ed623b80ad4 f412' +
    '12d5b10d30470 fc1089c3e5910604c f412ae4dcc1c9502e f40d7407ddb633f6' +
    '0 f411d07e674c48c34 f40ef38b930508b40 fc1266f895c469d5a f4119a0eb0' +
    'a32cf14 fc122bc011e7c6062 f40faa01cfd291250 fc12c5599b705ed5e fc12' +
    '02be046bcc2b0 f41174524448ee940 f41249b7868d7cd58 fc11ed84d2ba3e62' +
    '8/fc11ed84d2ba3e628 f41249b7868d7cd58 f41174524448ee940 fc1202be04' +
    '6bcc2b0 fc12c5599b705ed5e f40faa01cfd291250 fc122bc011e7c6062 f411' +
    '9a0eb0a32cf14 fc1266f895c469d5a f40ef38b930508b40 f411d07e674c48c3' +
    '4 f40d7407ddb633f60 f412ae4dcc1c9502e fc1089c3e5910604c f41212d5b1' +
    '0d30470 f41149ed623b80ad4 f411b388ea928f2bc f41141e70351a6ea8 fc12' +
    '0a366d4853c1a fc1263a5d2544456e fc12a6417cb441154 fc12da88bd6dfbc2' +
    'a f412e1b0c4147a5f4 f411857692d545a7c fc11955d55bd1d5b6 fc11f42481' +
    'fecc4fa fc10ac0d919469318 f412c0b751279371a f412234863a3b99cc f412' +
    '07f1eee4a061e f4122222ddc273224 fc128a60224d29d80 fc1184d30b92f55b' +
    '4 fc10a0c3f0de76a70 fc12402cb6be01dee fc10c647b156e1a90 fc11b15f0e' +
    '61db292 fc0d40cbf2e743ae0 fc11050b2a36e02f2 f4115c7c31ad74504|f429' +
    '594de54587042',
    'sumprod|f4115c7c31ad74504 fc11050b2a36e02f2 fc0d40cbf2e743ae0 fc11' +
    'b15f0e61db292 fc10c647b156e1a90 fc12402cb6be01dee fc10a0c3f0de76a7' +
    '0 fc1184d30b92f55b4 fc128a60224d29d80 f4122222ddc273224 f41207f1ee' +
    'e4a061e f412234863a3b99cc f412c0b751279371a fc10ac0d919469318 fc11' +
    'f42481fecc4fa fc11955d55bd1d5b6 f411857692d545a7c f412e1b0c4147a5f' +
    '4 fc12da88bd6dfbc2a fc12a6417cb441154 fc1263a5d2544456e fc120a366d' +
    '4853c1a f41141e70351a6ea8 f411b388ea928f2bc f41149ed623b80ad4 f412' +
    '12d5b10d30470 fc1089c3e5910604c f412ae4dcc1c9502e f40d7407ddb633f6' +
    '0 f411d07e674c48c34 f40ef38b930508b40 fc1266f895c469d5a f4119a0eb0' +
    'a32cf14 fc122bc011e7c6062 f40faa01cfd291250 fc12c5599b705ed5e fc12' +
    '02be046bcc2b0 f41174524448ee940 f41249b7868d7cd58 fc11ed84d2ba3e62' +
    '8/fc115c7c31ad74504 f411050b2a36e02f2 f40d40cbf2e743ae0 f411b15f0e' +
    '61db292 f410c647b156e1a90 f412402cb6be01dee f410a0c3f0de76a70 f411' +
    '84d30b92f55b4 f4128a60224d29d80 fc122222ddc273224 fc1207f1eee4a061' +
    'e fc12234863a3b99cc fc12c0b751279371a f410ac0d919469318 f411f42481' +
    'fecc4fa f411955d55bd1d5b6 fc11857692d545a7c fc12e1b0c4147a5f4 f412' +
    'da88bd6dfbc2a f412a6417cb441154 f41263a5d2544456e f4120a366d4853c1' +
    'a fc1141e70351a6ea8 fc11b388ea928f2bc fc1149ed623b80ad4 fc1212d5b1' +
    '0d30470 f41089c3e5910604c fc12ae4dcc1c9502e fc0d7407ddb633f60 fc11' +
    'd07e674c48c34 fc0ef38b930508b40 f41266f895c469d5a fc119a0eb0a32cf1' +
    '4 f4122bc011e7c6062 fc0faa01cfd291250 f412c5599b705ed5e f41202be04' +
    '6bcc2b0 fc1174524448ee940 fc1249b7868d7cd58 f411ed84d2ba3e628|fc2a' +
    '6ef87e567538c',
    'hypots|fc12cc5ec6f9483ae f4116d38b059dbcd0 fc0cca80f564956c0 fc11d' +
    'edc41bcd404d fc11c66e859aae3f8 fc117d9c528967f3a f411c083165e12bc4' +
    ' fc111719cc548e636 f4129cdccf2f05b02 f4114a1d840447f30 f4109b6b888' +
    'd8eb08 f41244e97baae8aa0 fc122a3d0fc449f05 fc112c9bbff6cbffe fc120' +
    'b2ff38c875b0 f412dd7cd6bb5407c f411a60eefd771cc4 fc11faaefc1cdbf5a' +
    ' f4114cc5382098b58 fc11cc2f06e7621a2 f40bac7d0b1b12980 fc127ccf0c7' +
    '06a655 f412d84e9edaf6d06 f412254aa74658532 fc11ef115c3343622 f40ee' +
    '52521cb78d40 fc112800116da4f60 fc104af929ab937d4 f412c618d10fe2d46' +
    ' fc12d2f5b8ce8b3a3 fc108588f682ec39c f4127857216135fe0 f4124e753b4' +
    '5381bc f412c9a6262f0dfbe f412b405c8ff2f80c fc12ae8b64c5216c7 f4113' +
    'ae99e98de388 f41241e74c0dde8a8 fc107b32771514ac8 fc10e29e7954d343c' +
    '|f414c9260444884b7',
    'fsum|fc12cc5ec6f9483ae f4116d38b059dbcd0 fc0cca80f564956c0 fc11ded' +
    'c41bcd404d fc11c66e859aae3f8 fc117d9c528967f3a f411c083165e12bc4 f' +
    'c111719cc548e636 f4129cdccf2f05b02 f4114a1d840447f30 f4109b6b888d8' +
    'eb08 f41244e97baae8aa0 fc122a3d0fc449f05 fc112c9bbff6cbffe fc120b2' +
    'ff38c875b0 f412dd7cd6bb5407c f411a60eefd771cc4 fc11faaefc1cdbf5a f' +
    '4114cc5382098b58 fc11cc2f06e7621a2 f40bac7d0b1b12980 fc127ccf0c706' +
    'a655 f412d84e9edaf6d06 f412254aa74658532 fc11ef115c3343622 f40ee52' +
    '521cb78d40 fc112800116da4f60 fc104af929ab937d4 f412c618d10fe2d46 f' +
    'c12d2f5b8ce8b3a3 fc108588f682ec39c f4127857216135fe0 f4124e753b453' +
    '81bc f412c9a6262f0dfbe f412b405c8ff2f80c fc12ae8b64c5216c7 f4113ae' +
    '99e98de388 f41241e74c0dde8a8 fc107b32771514ac8 fc10e29e7954d343c|f' +
    '4140be16ffcd3485',
    'prod|fc12cc5ec6f9483ae f4116d38b059dbcd0 fc0cca80f564956c0 fc11ded' +
    'c41bcd404d fc11c66e859aae3f8 fc117d9c528967f3a f411c083165e12bc4 f' +
    'c111719cc548e636 f4129cdccf2f05b02 f4114a1d840447f30 f4109b6b888d8' +
    'eb08 f41244e97baae8aa0 fc122a3d0fc449f05 fc112c9bbff6cbffe fc120b2' +
    'ff38c875b0 f412dd7cd6bb5407c f411a60eefd771cc4 fc11faaefc1cdbf5a f' +
    '4114cc5382098b58 fc11cc2f06e7621a2 f40bac7d0b1b12980 fc127ccf0c706' +
    'a655 f412d84e9edaf6d06 f412254aa74658532 fc11ef115c3343622 f40ee52' +
    '521cb78d40 fc112800116da4f60 fc104af929ab937d4 f412c618d10fe2d46 f' +
    'c12d2f5b8ce8b3a3 fc108588f682ec39c f4127857216135fe0 f4124e753b453' +
    '81bc f412c9a6262f0dfbe f412b405c8ff2f80c fc12ae8b64c5216c7 f4113ae' +
    '99e98de388 f41241e74c0dde8a8 fc107b32771514ac8 fc10e29e7954d343c|f' +
    '6e5584e59ddfb5aa',
    'dist|fc12cc5ec6f9483ae f4116d38b059dbcd0 fc0cca80f564956c0 fc11ded' +
    'c41bcd404d fc11c66e859aae3f8 fc117d9c528967f3a f411c083165e12bc4 f' +
    'c111719cc548e636 f4129cdccf2f05b02 f4114a1d840447f30 f4109b6b888d8' +
    'eb08 f41244e97baae8aa0 fc122a3d0fc449f05 fc112c9bbff6cbffe fc120b2' +
    'ff38c875b0 f412dd7cd6bb5407c f411a60eefd771cc4 fc11faaefc1cdbf5a f' +
    '4114cc5382098b58 fc11cc2f06e7621a2 f40bac7d0b1b12980 fc127ccf0c706' +
    'a655 f412d84e9edaf6d06 f412254aa74658532 fc11ef115c3343622 f40ee52' +
    '521cb78d40 fc112800116da4f60 fc104af929ab937d4 f412c618d10fe2d46 f' +
    'c12d2f5b8ce8b3a3 fc108588f682ec39c f4127857216135fe0 f4124e753b453' +
    '81bc f412c9a6262f0dfbe f412b405c8ff2f80c fc12ae8b64c5216c7 f4113ae' +
    '99e98de388 f41241e74c0dde8a8 fc107b32771514ac8 fc10e29e7954d343c/f' +
    '4121e66ad39cbe36 f732048f3dce078e9 f55079576e7aa8112 fc033e745ef8c' +
    'c134 fbe7903a77c7060a5 f1c581a0e0d0652b0 f404184dfe3e29ef2 f4129db' +
    'b1b5ef49e0 fc028dfe6ec5f303c f74279f890ca5dac2 fc036d4a8cee7d9ae f' +
    'c12e49ab66782020 f4030efa1ca608e10 f4f7239ba31273317 fc038fe477209' +
    'b258 f5ed49d277f392f28 fc03ff626c6ccce32 f402e3177aa428db8 f404319' +
    '7cdb690b54 fc02994d53ccb4c6e f4039c0741b693450 fc038dfabeb4ade6a f' +
    'e58359ed8a24b0d4 f41219d5495eb6408 f403b6e41dfc6b744 fbd6ec23f69b1' +
    '69c7 fc04380badf49dd78 f3abcad14eae93c02 fd72509dd686085ec fc03e34' +
    '44c1784a58 fc039e4e9d738607a fc1239422a5d341ab ffc2f4f7bdaf724f3 f' +
    '3a03728fe1b041eb f4024caf9c45cead4 fbd6c27c50229feff f4040d4d055e6' +
    '328c f4041434d93537210 f4043308943e5b344 f99287a34e9ace6da|f7c2f4f' +
    '7bdaf724f3',
    'dist|fc12cc5ec6f9483ae f4116d38b059dbcd0 fc0cca80f564956c0 fc11ded' +
    'c41bcd404d fc11c66e859aae3f8 fc117d9c528967f3a f411c083165e12bc4 f' +
    'c111719cc548e636 f4129cdccf2f05b02 f4114a1d840447f30 f4109b6b888d8' +
    'eb08 f41244e97baae8aa0 fc122a3d0fc449f05 fc112c9bbff6cbffe fc120b2' +
    'ff38c875b0 f412dd7cd6bb5407c f411a60eefd771cc4 fc11faaefc1cdbf5a f' +
    '4114cc5382098b58 fc11cc2f06e7621a2 f40bac7d0b1b12980 fc127ccf0c706' +
    'a655 f412d84e9edaf6d06 f412254aa74658532 fc11ef115c3343622 f40ee52' +
    '521cb78d40 fc112800116da4f60 fc104af929ab937d4 f412c618d10fe2d46 f' +
    'c12d2f5b8ce8b3a3 fc108588f682ec39c f4127857216135fe0 f4124e753b453' +
    '81bc f412c9a6262f0dfbe f412b405c8ff2f80c fc12ae8b64c5216c7 f4113ae' +
    '99e98de388 f41241e74c0dde8a8 fc107b32771514ac8 fc10e29e7954d343c/f' +
    '4116d38b059dbcd0 fc0cca80f564956c0 fc11dedc41bcd404d fc11c66e859aa' +
    'e3f8 fc117d9c528967f3a f411c083165e12bc4 fc111719cc548e636 f4129cd' +
    'ccf2f05b02 f4114a1d840447f30 f4109b6b888d8eb08 f41244e97baae8aa0 f' +
    'c122a3d0fc449f05 fc112c9bbff6cbffe fc120b2ff38c875b0 f412dd7cd6bb5' +
    '407c f411a60eefd771cc4 fc11faaefc1cdbf5a f4114cc5382098b58 fc11cc2' +
    'f06e7621a2 f40bac7d0b1b12980 fc127ccf0c706a655 f412d84e9edaf6d06 f' +
    '412254aa74658532 fc11ef115c3343622 f40ee52521cb78d40 fc112800116da' +
    '4f60 fc104af929ab937d4 f412c618d10fe2d46 fc12d2f5b8ce8b3a3 fc10858' +
    '8f682ec39c f4127857216135fe0 f4124e753b45381bc f412c9a6262f0dfbe f' +
    '412b405c8ff2f80c fc12ae8b64c5216c7 f4113ae99e98de388 f41241e74c0dd' +
    'e8a8 fc107b32771514ac8 fc10e29e7954d343c fc12cc5ec6f9483ae|f4154da' +
    '0e1d562ce4',
    'sumprod|fc12cc5ec6f9483ae f4116d38b059dbcd0 fc0cca80f564956c0 fc11' +
    'dedc41bcd404d fc11c66e859aae3f8 fc117d9c528967f3a f411c083165e12bc' +
    '4 fc111719cc548e636 f4129cdccf2f05b02 f4114a1d840447f30 f4109b6b88' +
    '8d8eb08 f41244e97baae8aa0 fc122a3d0fc449f05 fc112c9bbff6cbffe fc12' +
    '0b2ff38c875b0 f412dd7cd6bb5407c f411a60eefd771cc4 fc11faaefc1cdbf5' +
    'a f4114cc5382098b58 fc11cc2f06e7621a2 f40bac7d0b1b12980 fc127ccf0c' +
    '706a655 f412d84e9edaf6d06 f412254aa74658532 fc11ef115c3343622 f40e' +
    'e52521cb78d40 fc112800116da4f60 fc104af929ab937d4 f412c618d10fe2d4' +
    '6 fc12d2f5b8ce8b3a3 fc108588f682ec39c f4127857216135fe0 f4124e753b' +
    '45381bc f412c9a6262f0dfbe f412b405c8ff2f80c fc12ae8b64c5216c7 f411' +
    '3ae99e98de388 f41241e74c0dde8a8 fc107b32771514ac8 fc10e29e7954d343' +
    'c/f4121e66ad39cbe36 f732048f3dce078e9 f55079576e7aa8112 fc033e745e' +
    'f8cc134 fbe7903a77c7060a5 f1c581a0e0d0652b0 f404184dfe3e29ef2 f412' +
    '9dbb1b5ef49e0 fc028dfe6ec5f303c f74279f890ca5dac2 fc036d4a8cee7d9a' +
    'e fc12e49ab66782020 f4030efa1ca608e10 f4f7239ba31273317 fc038fe477' +
    '209b258 f5ed49d277f392f28 fc03ff626c6ccce32 f402e3177aa428db8 f404' +
    '3197cdb690b54 fc02994d53ccb4c6e f4039c0741b693450 fc038dfabeb4ade6' +
    'a fe58359ed8a24b0d4 f41219d5495eb6408 f403b6e41dfc6b744 fbd6ec23f6' +
    '9b169c7 fc04380badf49dd78 f3abcad14eae93c02 fd72509dd686085ec fc03' +
    'e3444c1784a58 fc039e4e9d738607a fc1239422a5d341ab ffc2f4f7bdaf724f' +
    '3 f3a03728fe1b041eb f4024caf9c45cead4 fbd6c27c50229feff f4040d4d05' +
    '5e6328c f4041434d93537210 f4043308943e5b344 f99287a34e9ace6da|ffd6' +
    '4740515892ce5',
    'sumprod|fc12cc5ec6f9483ae f4116d38b059dbcd0 fc0cca80f564956c0 fc11' +
    'dedc41bcd404d fc11c66e859aae3f8 fc117d9c528967f3a f411c083165e12bc' +
    '4 fc111719cc548e636 f4129cdccf2f05b02 f4114a1d840447f30 f4109b6b88' +
    '8d8eb08 f41244e97baae8aa0 fc122a3d0fc449f05 fc112c9bbff6cbffe fc12' +
    '0b2ff38c875b0 f412dd7cd6bb5407c f411a60eefd771cc4 fc11faaefc1cdbf5' +
    'a f4114cc5382098b58 fc11cc2f06e7621a2 f40bac7d0b1b12980 fc127ccf0c' +
    '706a655 f412d84e9edaf6d06 f412254aa74658532 fc11ef115c3343622 f40e' +
    'e52521cb78d40 fc112800116da4f60 fc104af929ab937d4 f412c618d10fe2d4' +
    '6 fc12d2f5b8ce8b3a3 fc108588f682ec39c f4127857216135fe0 f4124e753b' +
    '45381bc f412c9a6262f0dfbe f412b405c8ff2f80c fc12ae8b64c5216c7 f411' +
    '3ae99e98de388 f41241e74c0dde8a8 fc107b32771514ac8 fc10e29e7954d343' +
    'c/fc10e29e7954d343c fc107b32771514ac8 f41241e74c0dde8a8 f4113ae99e' +
    '98de388 fc12ae8b64c5216c7 f412b405c8ff2f80c f412c9a6262f0dfbe f412' +
    '4e753b45381bc f4127857216135fe0 fc108588f682ec39c fc12d2f5b8ce8b3a' +
    '3 f412c618d10fe2d46 fc104af929ab937d4 fc112800116da4f60 f40ee52521' +
    'cb78d40 fc11ef115c3343622 f412254aa74658532 f412d84e9edaf6d06 fc12' +
    '7ccf0c706a655 f40bac7d0b1b12980 fc11cc2f06e7621a2 f4114cc5382098b5' +
    '8 fc11faaefc1cdbf5a f411a60eefd771cc4 f412dd7cd6bb5407c fc120b2ff3' +
    '8c875b0 fc112c9bbff6cbffe fc122a3d0fc449f05 f41244e97baae8aa0 f410' +
    '9b6b888d8eb08 f4114a1d840447f30 f4129cdccf2f05b02 fc111719cc548e63' +
    '6 f411c083165e12bc4 fc117d9c528967f3a fc11c66e859aae3f8 fc11dedc41' +
    'bcd404d fc0cca80f564956c0 f4116d38b059dbcd0 fc12cc5ec6f9483ae|f426' +
    '9f7ceceac91b3',
    'sumprod|fc12cc5ec6f9483ae f4116d38b059dbcd0 fc0cca80f564956c0 fc11' +
    'dedc41bcd404d fc11c66e859aae3f8 fc117d9c528967f3a f411c083165e12bc' +
    '4 fc111719cc548e636 f4129cdccf2f05b02 f4114a1d840447f30 f4109b6b88' +
    '8d8eb08 f41244e97baae8aa0 fc122a3d0fc449f05 fc112c9bbff6cbffe fc12' +
    '0b2ff38c875b0 f412dd7cd6bb5407c f411a60eefd771cc4 fc11faaefc1cdbf5' +
    'a f4114cc5382098b58 fc11cc2f06e7621a2 f40bac7d0b1b12980 fc127ccf0c' +
    '706a655 f412d84e9edaf6d06 f412254aa74658532 fc11ef115c3343622 f40e' +
    'e52521cb78d40 fc112800116da4f60 fc104af929ab937d4 f412c618d10fe2d4' +
    '6 fc12d2f5b8ce8b3a3 fc108588f682ec39c f4127857216135fe0 f4124e753b' +
    '45381bc f412c9a6262f0dfbe f412b405c8ff2f80c fc12ae8b64c5216c7 f411' +
    '3ae99e98de388 f41241e74c0dde8a8 fc107b32771514ac8 fc10e29e7954d343' +
    'c/f412cc5ec6f9483ae fc116d38b059dbcd0 f40cca80f564956c0 f411dedc41' +
    'bcd404d f411c66e859aae3f8 f4117d9c528967f3a fc11c083165e12bc4 f411' +
    '1719cc548e636 fc129cdccf2f05b02 fc114a1d840447f30 fc109b6b888d8eb0' +
    '8 fc1244e97baae8aa0 f4122a3d0fc449f05 f4112c9bbff6cbffe f4120b2ff3' +
    '8c875b0 fc12dd7cd6bb5407c fc11a60eefd771cc4 f411faaefc1cdbf5a fc11' +
    '4cc5382098b58 f411cc2f06e7621a2 fc0bac7d0b1b12980 f4127ccf0c706a65' +
    '5 fc12d84e9edaf6d06 fc12254aa74658532 f411ef115c3343622 fc0ee52521' +
    'cb78d40 f4112800116da4f60 f4104af929ab937d4 fc12c618d10fe2d46 f412' +
    'd2f5b8ce8b3a3 f4108588f682ec39c fc127857216135fe0 fc124e753b45381b' +
    'c fc12c9a6262f0dfbe fc12b405c8ff2f80c f412ae8b64c5216c7 fc113ae99e' +
    '98de388 fc1241e74c0dde8a8 f4107b32771514ac8 f410e29e7954d343c|fc2a' +
    '982c6070f9840',
    'dist|f3ff0000000000000 f4000000000000000/f3ff0000000000000|!ValueE' +
    'rror:both points must have the same number of dimensions',
    'sumprod|f3ff0000000000000 f4000000000000000/f3ff0000000000000|!Val' +
    'ueError:Inputs are not the same length',
    'sumprod|f6126c2d4256ffcc3 f3ddb7cdfd9d7bdbb/f1eb67e9c127b6e74 f420' +
    '2a05f20000000|f4000000000000000',
    'sumprod|f7e37e43c8800759c ffe37e43c8800759c/f40f86a0000000000 f3ee' +
    '4f8b588e368f1|f7f423a516e7b058f',
    'sumprod|f1eb8be787abaf980 f3ff0000000000000/f1ebd3e314b3a0f97 f000' +
    '00000000007e8|f0000000000001336',
    'sumprod|f7fee42d130773b76 f3fb999999999999a fffee42d130773b76/f3ff' +
    '0000000000000 f3fb999999999999a f3ff0000000000000|f3f847ae147ae147' +
    'c',
    'sumprod|f7e7199999999999a ffe70000000000000/f3ff4cccccccccccd f3ff' +
    '6e147ae147ae1|f7b3051eb851eb852',
    'factorial|i0|i1',
    'factorial|i1|i1',
    'factorial|i2|i2',
    'factorial|i3|i6',
    'factorial|i4|i24',
    'factorial|i5|i120',
    'factorial|i6|i720',
    'factorial|i7|i5040',
    'factorial|i8|i40320',
    'factorial|i9|i362880',
    'factorial|i10|i3628800',
    'factorial|i11|i39916800',
    'factorial|i12|i479001600',
    'factorial|i13|i6227020800',
    'factorial|i14|i87178291200',
    'factorial|i15|i1307674368000',
    'factorial|i16|i20922789888000',
    'factorial|i17|i355687428096000',
    'factorial|i18|i6402373705728000',
    'factorial|i19|i121645100408832000',
    'factorial|i20|i2432902008176640000',
    'factorial|i21|i51090942171709440000',
    'factorial|i22|i1124000727777607680000',
    'factorial|i23|i25852016738884976640000',
    'factorial|i24|i620448401733239439360000',
    'factorial|i25|i15511210043330985984000000',
    'factorial|i33|i8683317618811886495518194401280000000',
    'factorial|i64|i126886932185884164103433389335161480802865516174545' +
    '192198801894375214704230400000000000000',
    'factorial|i100|i93326215443944152681699238856266700490715968264381' +
    '621468592963895217599993229915608941463976156518286253697920827223' +
    '758251185210916864000000000000000000000000',
    'factorial|i127|i30126600184576595448099770775270596923241649186736' +
    '217990533469005966672076184808090678606920977137619846097799457727' +
    '839655638510333007723262977730878518699825002706617912441225976217' +
    '60000000000000000000000000000000',
    'factorial|i128|i38562048236258042173567706592346364061749310959022' +
    '359027882840327637340257516554356068616858850736153403005183305891' +
    '634759217293226249885776611495524503935776003464470927924769249558' +
    '5280000000000000000000000000000000',
    'factorial|i129|i49745042224772874403902341504126809639656611137138' +
    '843145968864022652168932196355119328515747917449637889876686464600' +
    '208839390308261862352651828829226610077151044469167497022952331930' +
    '501120000000000000000000000000000000',
    'factorial|i255|i33508506849329791176526651237548149420225840635917' +
    '407025767798842862087990357327710056261381267633142592808021185022' +
    '824459265501355222518567276925331930704128110833303256593220417000' +
    '297921662507342533905137544660457112403384627010340202629925813784' +
    '231472766366436471553963053525411055414394348401099150682854306750' +
    '685916385819806041629403833565867391982687821049246140766057935628' +
    '652419821762074286209697768031494674313868079724382476891586560000' +
    '00000000000000000000000000000000000000000000000000000000000',
    'factorial|i500|i12201368259911100687012387854230469262535743428031' +
    '928421924135883858453731538819976054964475022032818630136164771482' +
    '035841633787220781772004807852051593292854779075719393306037729608' +
    '590862704291745478824249127263443056701732707694610628023104526442' +
    '188787894657547771498634943677810376442740338273653974713864778784' +
    '954384895955375379904232410612713269843277457155463099772027810145' +
    '610811883737095310163563244329870295638966289116589747695720879269' +
    '288712817800702651745077684107196243903943225364226052349458501299' +
    '185715012487069615681416253590566934238130088562492468915641267756' +
    '544818865065938479517753608940057452389403357984763639449053130623' +
    '237490664450488246650759467358620746379251842004593696929810222639' +
    '719525971909452178233317569345815085523328207628200234026269078983' +
    '424517120062077146409794561161276291459512372299133401695523638509' +
    '428855920187274337951730145863575708283557801587354327688886801203' +
    '998823847021514676054454076635359841744304801289383138968816394874' +
    '696588175045069263653381750554781286400000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '00000000000000000000000000000',
    'factorial|i1000|i4023872600770937735437024339230039857193748642107' +
    '146325437999104299385123986290205920442084869694048004799886101971' +
    '960586316668729948085589013238296699445909974245040870737599188236' +
    '277271887325197795059509952761208749754624970436014182780946464962' +
    '910563938874378864873371191810458257836478499770124766328898359557' +
    '354325131853239584630755574091142624174743493475534286465766116677' +
    '973966688202912073791438537195882498081268678383745597317461360853' +
    '795345242215865932019280908782973084313928444032812315586110369768' +
    '013573042161687476096758713483120254785893207671691324484262361314' +
    '125087802080002616831510273418279777047846358681701643650241536913' +
    '982812648102130927612448963599287051149649754199093422215668325720' +
    '808213331861168115536158365469840467089756029009505376164758477284' +
    '218896796462449451607653534081989013854424879849599533191017233555' +
    '566021394503997362807501378376153071277619268490343526252000158885' +
    '351473316117021039681759215109077880193931781141945452572238655414' +
    '610628921879602238389714760885062768629671466746975629112340824392' +
    '081601537808898939645182632436716167621791689097799119037540312746' +
    '222899880051954444142820121873617459926429565817466283029555702990' +
    '243241531816172104658320367869061172601587835207515162842255402651' +
    '704833042261439742869330616908979684825901254583271682264580665267' +
    '699586526822728070757813918581788896522081643483448259932660433676' +
    '601769996128318607883861502794659551311565520360939881806121385586' +
    '003014356945272242063446317974605946825731037900840244324384656572' +
    '450144028218852524709351906209290231364932734975655139587205596542' +
    '287497740114133469627154228458623773875382304838656889764619273838' +
    '149001407673104466402598994902222217659043399018860185665264850617' +
    '997023561938970178600408118897299183110211712298459016419210688843' +
    '871218556461249607987229085192968193723886426148396573822911231250' +
    '241866493531439701374285319266498753372189406942814341185201580141' +
    '233448280150513996942901534830776445690990731524332782882698646027' +
    '898643211390835062170950025973898635542771967428222487575867657523' +
    '442202075736305694988250879689281627538488633969099598262809561214' +
    '509948717012445164612603790293091208890869420285106401821543994571' +
    '568059418727489980942547421735824010636774045957417851608292301353' +
    '580818400969963725242305608559037006242712434169090041536901059339' +
    '838357779394109700277534720000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '00000000000',
    'factorial|i-1|!ValueError:factorial() not defined for negative val' +
    'ues',
    'factorial|i-1000000000000000000000000000000|!ValueError:factorial(' +
    ') not defined for negative values',
    'factorial|i9223372036854775808|!OverflowError:factorial() argument' +
    ' should not exceed 9223372036854775807',
    'comb|i0 i0|i1',
    'comb|i0 i1|i0',
    'comb|i0 i2|i0',
    'comb|i0 i3|i0',
    'comb|i0 i5|i0',
    'comb|i0 i20|i0',
    'comb|i0 i21|i0',
    'comb|i0 i30|i0',
    'comb|i0 i61|i0',
    'comb|i0 i-1|!ValueError:k must be a non-negative integer',
    'comb|i1 i0|i1',
    'comb|i1 i1|i1',
    'comb|i1 i2|i0',
    'comb|i1 i3|i0',
    'comb|i1 i5|i0',
    'comb|i1 i20|i0',
    'comb|i1 i21|i0',
    'comb|i1 i30|i0',
    'comb|i1 i61|i0',
    'comb|i1 i-1|!ValueError:k must be a non-negative integer',
    'comb|i2 i0|i1',
    'comb|i2 i1|i2',
    'comb|i2 i2|i1',
    'comb|i2 i3|i0',
    'comb|i2 i5|i0',
    'comb|i2 i20|i0',
    'comb|i2 i21|i0',
    'comb|i2 i30|i0',
    'comb|i2 i61|i0',
    'comb|i2 i-1|!ValueError:k must be a non-negative integer',
    'comb|i3 i0|i1',
    'comb|i3 i1|i3',
    'comb|i3 i2|i3',
    'comb|i3 i3|i1',
    'comb|i3 i5|i0',
    'comb|i3 i20|i0',
    'comb|i3 i21|i0',
    'comb|i3 i30|i0',
    'comb|i3 i61|i0',
    'comb|i3 i-1|!ValueError:k must be a non-negative integer',
    'comb|i5 i0|i1',
    'comb|i5 i1|i5',
    'comb|i5 i2|i10',
    'comb|i5 i3|i10',
    'comb|i5 i5|i1',
    'comb|i5 i20|i0',
    'comb|i5 i21|i0',
    'comb|i5 i30|i0',
    'comb|i5 i61|i0',
    'comb|i5 i-1|!ValueError:k must be a non-negative integer',
    'comb|i20 i0|i1',
    'comb|i20 i1|i20',
    'comb|i20 i2|i190',
    'comb|i20 i3|i1140',
    'comb|i20 i5|i15504',
    'comb|i20 i20|i1',
    'comb|i20 i21|i0',
    'comb|i20 i30|i0',
    'comb|i20 i61|i0',
    'comb|i20 i-1|!ValueError:k must be a non-negative integer',
    'comb|i21 i0|i1',
    'comb|i21 i1|i21',
    'comb|i21 i2|i210',
    'comb|i21 i3|i1330',
    'comb|i21 i5|i20349',
    'comb|i21 i20|i21',
    'comb|i21 i21|i1',
    'comb|i21 i30|i0',
    'comb|i21 i61|i0',
    'comb|i21 i-1|!ValueError:k must be a non-negative integer',
    'comb|i30 i0|i1',
    'comb|i30 i1|i30',
    'comb|i30 i2|i435',
    'comb|i30 i3|i4060',
    'comb|i30 i5|i142506',
    'comb|i30 i20|i30045015',
    'comb|i30 i21|i14307150',
    'comb|i30 i30|i1',
    'comb|i30 i61|i0',
    'comb|i30 i-1|!ValueError:k must be a non-negative integer',
    'comb|i61 i0|i1',
    'comb|i61 i1|i61',
    'comb|i61 i2|i1830',
    'comb|i61 i3|i35990',
    'comb|i61 i5|i5949147',
    'comb|i61 i20|i6236646703759395',
    'comb|i61 i21|i12176310231149295',
    'comb|i61 i30|i232714176627630544',
    'comb|i61 i61|i1',
    'comb|i61 i-1|!ValueError:k must be a non-negative integer',
    'comb|i62 i0|i1',
    'comb|i62 i1|i62',
    'comb|i62 i2|i1891',
    'comb|i62 i3|i37820',
    'comb|i62 i5|i6471002',
    'comb|i62 i20|i9206478467454345',
    'comb|i62 i21|i18412956934908690',
    'comb|i62 i30|i450883717216034179',
    'comb|i62 i61|i62',
    'comb|i62 i-1|!ValueError:k must be a non-negative integer',
    'comb|i66 i0|i1',
    'comb|i66 i1|i66',
    'comb|i66 i2|i2145',
    'comb|i66 i3|i45760',
    'comb|i66 i5|i8936928',
    'comb|i66 i20|i40661170824914640',
    'comb|i66 i21|i89067326568860640',
    'comb|i66 i30|i5516694892996182896',
    'comb|i66 i61|i8936928',
    'comb|i66 i-1|!ValueError:k must be a non-negative integer',
    'comb|i67 i0|i1',
    'comb|i67 i1|i67',
    'comb|i67 i2|i2211',
    'comb|i67 i3|i47905',
    'comb|i67 i5|i9657648',
    'comb|i67 i20|i57963796707857040',
    'comb|i67 i21|i129728497393775280',
    'comb|i67 i30|i9989690752182277136',
    'comb|i67 i61|i99795696',
    'comb|i67 i-1|!ValueError:k must be a non-negative integer',
    'comb|i68 i0|i1',
    'comb|i68 i1|i68',
    'comb|i68 i2|i2278',
    'comb|i68 i3|i50116',
    'comb|i68 i5|i10424128',
    'comb|i68 i20|i82115378669464140',
    'comb|i68 i21|i187692294101632320',
    'comb|i68 i30|i17876288714431443296',
    'comb|i68 i61|i969443904',
    'comb|i68 i-1|!ValueError:k must be a non-negative integer',
    'comb|i100 i0|i1',
    'comb|i100 i1|i100',
    'comb|i100 i2|i4950',
    'comb|i100 i3|i161700',
    'comb|i100 i5|i75287520',
    'comb|i100 i20|i535983370403809682970',
    'comb|i100 i21|i2041841411062132125600',
    'comb|i100 i30|i29372339821610944823963760',
    'comb|i100 i61|i9013924030034630492634340800',
    'comb|i100 i-1|!ValueError:k must be a non-negative integer',
    'comb|i200 i0|i1',
    'comb|i200 i1|i200',
    'comb|i200 i2|i19900',
    'comb|i200 i3|i1313400',
    'comb|i200 i5|i2535650040',
    'comb|i200 i20|i1613587787967350073386147640',
    'comb|i200 i21|i13830752468291572057595551200',
    'comb|i200 i30|i409681705022127773530866523638950880',
    'comb|i200 i61|i161585357196335981911571084046411503619683699764752' +
    '00',
    'comb|i200 i-1|!ValueError:k must be a non-negative integer',
    'comb|i-1 i0|!ValueError:n must be a non-negative integer',
    'comb|i-1 i1|!ValueError:n must be a non-negative integer',
    'comb|i-1 i2|!ValueError:n must be a non-negative integer',
    'comb|i-1 i3|!ValueError:n must be a non-negative integer',
    'comb|i-1 i5|!ValueError:n must be a non-negative integer',
    'comb|i-1 i20|!ValueError:n must be a non-negative integer',
    'comb|i-1 i21|!ValueError:n must be a non-negative integer',
    'comb|i-1 i30|!ValueError:n must be a non-negative integer',
    'comb|i-1 i61|!ValueError:n must be a non-negative integer',
    'comb|i-1 i-1|!ValueError:n must be a non-negative integer',
    'comb|i1000000 i0|i1',
    'comb|i1000000 i1|i1000000',
    'comb|i1000000 i2|i499999500000',
    'comb|i1000000 i3|i166666166667000000',
    'comb|i1000000 i5|i8333250000291666250000200000',
    'comb|i1000000 i20|i41095367320749427737765272527022502443573466309' +
    '4922099619273312508381769945477140601303679419374950000',
    'comb|i1000000 i21|i19568831149239529880576436772177124758821235638' +
    '174295294156234621053885824289439574213888254561264881000000',
    'comb|i1000000 i30|i37683480247142647239213134012257725673443914866' +
    '229997539087150758304525515513076064922955228181990714304360990966' +
    '01371828282060783759515970083300000',
    'comb|i1000000 i61|i19665298396202939763929025496404359205045582784' +
    '402981414921050621991272484652368506637727476087685304420880971753' +
    '858922068319241880781338790876526295432243095351508787294978440229' +
    '133360211581645982685698724969478227801513043306105627440768830537' +
    '65115030811247787709242501231291000000',
    'comb|i1000000 i-1|!ValueError:k must be a non-negative integer',
    'comb|i2147483648 i0|i1',
    'comb|i2147483648 i1|i2147483648',
    'comb|i2147483648 i2|i2305843008139952128',
    'comb|i2147483648 i3|i1650586716741330691367632896',
    'comb|i2147483648 i5|i380599382949285310124181851059140756844314624',
    'comb|i2147483648 i20|i17884329239594428666003650765473277951852278' +
    '515907209526475680573884280196864028020387859020806280949370077358' +
    '50025420444947883052546971695057418488126814512953893584896',
    'comb|i2147483648 i21|i18288716304662249962027009622420729558617209' +
    '708288985726320074558368636233014341483769608312930285570638351447' +
    '844182160901628829374301359124358165348556412163625144725801848012' +
    '8',
    'comb|i2147483648 i30|i34216517414721640451585293346128876363084860' +
    '008269205752442047059588416134275711390249002530605736612675316063' +
    '120272595784823437186402625220804947360187834830201581610924371735' +
    '536581324761270240792049956889599839095551443361027375495000033098' +
    '465280',
    'comb|i2147483648 i61|i34851120533575313852205216365863385303902257' +
    '109890204759032723538297547693956005851060686770776679731553211059' +
    '866220254788081202049337450334430351152138175644015297797980976963' +
    '876847866997925919943541966869086609662686051336784288088375945419' +
    '189352365900334400765383851569578408152390693974362649123470479826' +
    '994761363918616603420759591858312830828995659118412636263063456447' +
    '449906989648329062675573611557994137894494391193706167548105315847' +
    '9804497530604167171657626129349039518929387520',
    'comb|i2147483648 i-1|!ValueError:k must be a non-negative integer',
    'comb|i9223372036854775807 i0|i1',
    'comb|i9223372036854775807 i1|i9223372036854775807',
    'comb|i9223372036854775807 i2|i425352958651173079190867678736888627' +
    '21',
    'comb|i9223372036854775807 i3|i130772952820555849161508354586591767' +
    '819864935302625755135',
    'comb|i9223372036854775807 i5|i556246623937736999719077872148454753' +
    '653591031804033071208490159189041706228778675402421829631',
    'comb|i9223372036854775807 i20|i81596197360929748198918986285869860' +
    '635014596392892965991426439688017721251265501041980056141203305630' +
    '320394302377567433120459664079170472402826172078361729945688026278' +
    '772710596003910603601033819988744811095560363560828331949929908682' +
    '292060766132102400252125133812367697520045079506708754592622904767' +
    '40779757288336825079429521565931605336280207680989621129314305',
    'comb|i9223372036854775807 i21|i35837718335832518681610799624142970' +
    '646093211805995732050221146941980427842776120670220228822932974241' +
    '326653201247696660872030907567851685733436438751036814425529610178' +
    '317729010953237500081911332249769782994923317050633874470105811034' +
    '032608759233328493599824813519897597711097011655364222981752819962' +
    '452346293279437273055448011248772955121327573392668759287330309014' +
    '96021134606335',
    'comb|i9223372036854775807 i30|i33345077412766810663120136319899631' +
    '969384269151899953906905771057099586622822480150670136149880600845' +
    '805076691678504066518230201106368855147392194954292684394149748131' +
    '216507143121986438673560929367525672812714707918986995682640966529' +
    '333502805639558859346972160635496756316146721142298757487462706221' +
    '660198970071959311459775902658421694605274109176519965860094922120' +
    '060129249076733459219482276436955617251631030157565849954787848942' +
    '420447585707655279282585848463189950429664186910572929153811746509' +
    '9857051614762460718776900411284160249857',
    'comb|i9223372036854775807 i61|i14215713174559949282283046460765563' +
    '734696749518030646952742285806340767644083874636175283282455286524' +
    '473905305680419462949770947557574116511565912946841028555892071998' +
    '582709514568230946269088429367092560396409905404218576839115348439' +
    '568406427711012262602901048090547008759759893272024026638495839803' +
    '085438479607556725007770081895401494366717615960467357286635145470' +
    '680985707515473788255661111892107148029273923558066446995078149917' +
    '616490844955636774198872150906411155047684383470367051279157150556' +
    '503181426424380295248481394410834523730916436212887478556197794289' +
    '843885255660118165841672550619699718989587637964136414455337305547' +
    '447423509161404240744857315264166936582564090291952261997104819164' +
    '312462315391754651510954404592444070928416693089428764093044989400' +
    '908490102075936062661664809764593130062455950074688720782118909174' +
    '663685470115253352622425574304189026305776922031054646643951488745' +
    '149665626238749292346811990632821886007424375913531313403621398524' +
    '114031845811312376118444279918703154870957082215653945762189534939' +
    '5816378322435365013958356814788013957336086347775',
    'comb|i9223372036854775807 i-1|!ValueError:k must be a non-negative' +
    ' integer',
    'comb|i9223372036854775808 i0|i1',
    'comb|i9223372036854775808 i1|i9223372036854775808',
    'comb|i9223372036854775808 i2|i425352958651173079283101399105436385' +
    '28',
    'comb|i9223372036854775808 i3|i130772952820555849204043650451709075' +
    '738951703176314617856',
    'comb|i9223372036854775808 i5|i556246623937737000020619771203965678' +
    '908874756546101541583994658070340197361341754906578518016',
    'comb|i9223372036854775808 i20|i81596197360929748375852535176421894' +
    '125797401192171361920498399671808929467544287232516049731434224379' +
    '757743806258278900454882369898768101665924297006596261913305311499' +
    '577105724788531900360788179403897344661339014295936912567909878774' +
    '140504024040168007797738542851324906660628607531483625817789709484' +
    '17295039505052614441822267201293204326283331943667057169530880',
    'comb|i9223372036854775808 i21|i35837718335832518763206996985072718' +
    '845012198091865592685235743334873393834202560358237950074198475283' +
    '306709342451002291192425209945419118853896102830207286828355782256' +
    '679458956641263778854621928253680386595957137039378685565666174594' +
    '860940709163237175891885579651999997963222145467731920501797899469' +
    '161100885902342040463245584132141205915622789051984812650132385824' +
    '85642263920640',
    'comb|i9223372036854775808 i30|i33345077412766810771578552437756931' +
    '082219803595567304130812159093441457130260733623287275063006937616' +
    '885579767097078720360806255355619064970743722522734260578333364434' +
    '211607307836444180732864925260544453019149823078013375892602700930' +
    '211358233663763858849626000880675740989264187667497983588585307536' +
    '338182150554769314120050330572505805608547415348552332670761010610' +
    '240434854114234466077944732801518356934840109989824066238089931110' +
    '162216529970164611740917416554056382848258336356309357987505816809' +
    '3229608076876854951801503257017347735552',
    'comb|i9223372036854775808 i61|i14215713174559949376300559815226658' +
    '359311746037781400242092672171168985711589872348426244538990547285' +
    '061237866934338359312608920061280984110071000830675233747690068532' +
    '345465254411177215908480901158546230184459855055373953566090248826' +
    '473584678027965221366752177892302407960906732954803579780096595028' +
    '278616692295189860199840606466097251819884354428646582316876898670' +
    '562730378226197258303714639570836468189352175742309466095220694439' +
    '951928751518588828738708995166324238133126491461428533733428730988' +
    '349132015604807771491105876364734091591168423600050255631756060104' +
    '199397589736713067878752824442243268786216093035190004188257208939' +
    '202263144768244648142014730687214188147585065191440248848818475218' +
    '594632142797148359307270250881520091542330975694329463463017272853' +
    '355373674623538063335368419376588652976095855034608172041548600962' +
    '703239523418995005251261383308915035775573834740199091552379717657' +
    '896014624998908940231114861629377323774567494530091613149238966925' +
    '082082161877327913660513352982159738546347208843274330967242452915' +
    '4486838784180257657772461565002847374737512857600',
    'comb|i9223372036854775808 i-1|!ValueError:k must be a non-negative' +
    ' integer',
    'comb|i1000000000000000000000000000000 i0|i1',
    'comb|i1000000000000000000000000000000 i1|i100000000000000000000000' +
    '0000000',
    'comb|i1000000000000000000000000000000 i2|i499999999999999999999999' +
    '999999500000000000000000000000000000',
    'comb|i1000000000000000000000000000000 i3|i166666666666666666666666' +
    '666666166666666666666666666666666667000000000000000000000000000000',
    'comb|i1000000000000000000000000000000 i5|i833333333333333333333333' +
    '333325000000000000000000000000000029166666666666666666666666666625' +
    '0000000000000000000000000000200000000000000000000000000000',
    'comb|i1000000000000000000000000000000 i20|i41103176233121648584779' +
    '906176551800261810581728022388497795849283441152547469538203415764' +
    '442802268166331920488555337350644985455732366582476566961130700506' +
    '202168855534296127989296695073454282661032273390891158830525732257' +
    '185072412753545044182977140029356625594576627298329717418698040202' +
    '099822398157430174470665130763916832508572918529847207751650288794' +
    '427630965789520309441790325573996930537536546021818108296106540615' +
    '990046346984428595526867603327710396853843731346595451264108200566' +
    '994610900491763208089639978184869825754437499999999999999999999999' +
    '9950000000000000000000000000000',
    'comb|i1000000000000000000000000000000 i21|i19572941063391261230847' +
    '574369395112731975308931584185892507053942002352815670995444504689' +
    '265301640531134537964041439077042352424955108653669266768627524189' +
    '089295963754649899412706040452100431214450643252907249966217450763' +
    '792584259493200889320220235659835798733097964959366749818148051281' +
    '051566596281350393379383012724723992640678245257349478636367596259' +
    '169605997710750549718468833183544910105593399920467762754584096192' +
    '971102584070507823621303233813290223768645314017170523427406663157' +
    '103683939790406753717845698497608384640286778970574857350620287373' +
    '764880952380952380952380952381000000000000000000000000000000',
    'comb|i1000000000000000000000000000000 i30|i37699876288159056438529' +
    '215240061610456119148685459739381414972256587150598431564653952260' +
    '805950559520811774930249339468554583614363348993195920273175159052' +
    '578551768004595095313524046032550115623736710974150131418944048523' +
    '330265692172856790118515646869985083687155102341814872559985144833' +
    '476121359299613972813024361522754240301898637826559671744110489935' +
    '967546360034788466096241363886287915971537018492218705647314026434' +
    '873863165464619082113168195033429543216297914689448584499310054138' +
    '645567165947435103877421387395902708763792159533247259042061680651' +
    '808078084330461244701530802723321545821925084200765502086465276884' +
    '908121046316853343327822682076617680897530098838496082022174253194' +
    '923696061963370877372838113305649395094999028609662255067840702543' +
    '995596265372445344215009044488367501020881272512422881510784700833' +
    '33333333333333333333333300000000000000000000000000000',
    'comb|i1000000000000000000000000000000 i61|i19701319568021683118350' +
    '391179780397920487666053945478811740778099941631345798545444265852' +
    '075254361050347473578094130316639527329241531470052216422384741927' +
    '685153179042381200669653330477095503997314970397051217659340832734' +
    '125639843372693567820985602326856474293981807030739982025865216790' +
    '874813510866626441048542224302707176615835133353411018697620780860' +
    '191503272410077271672075677441360543007946679651091514407142370096' +
    '607577022142646402498172708838832134780305553544091854883769611482' +
    '669637817496603253597971957729098042217601698235670985422213145763' +
    '906945009578644454584829993661174095581303865253604307964119929784' +
    '160576792688239145857952144025327767725784387961437584861129060777' +
    '056013494021771107649704408340839257885489371604462556747039368065' +
    '141892526076790082493077547272324185145961185324272279100544983063' +
    '728849280259220107619812602753660892911657504123621267810140178731' +
    '312808158861429967110703135710971857729056878523649409803338829435' +
    '304442728465165200265085411863972644268421444408443312185567927956' +
    '365468061383121142272100063422523841391875268593821943964445819300' +
    '554239301132972808008835108533916134166704655298263077652409140794' +
    '060862796746386152117421315463401310249287537965670728542448744603' +
    '945180914352877402510613078678316970679232738285843029751671944904' +
    '590794427593829809218368693285715822210736971636677591828565991026' +
    '782453205728157076553770642016000760700003107305750294450356238552' +
    '535782468528565007365009779596991928280532411328911648125039067282' +
    '137037535350157899038385237661316819942430793429066870533341400579' +
    '878651998394853594148358517225049381403850974369798507706497643310' +
    '090797569139953535484937930482219359512006653270789368593076677181' +
    '711641301203103501434426229508196721311475410000000000000000000000' +
    '00000000',
    'comb|i1000000000000000000000000000000 i-1|!ValueError:k must be a ' +
    'non-negative integer',
    'comb|i1000000000000000000000000000000 i100000000000000000000000000' +
    '0000|i1',
    'comb|i1000000000000000000000000000000 i999999999999999999999999999' +
    '996|i4166666666666666666666666666641666666666666666666666666666712' +
    '4999999999999999999999999999750000000000000000000000000000',
    'comb|i10000000000000000000000000000000000000000 i10000000000000000' +
    '00000000000000|!OverflowError:min(n - k, k) must not exceed 922337' +
    '2036854775807',
    'comb|i5 i1000000000000000000000000000000|i0',
    'comb|i-1000000000000000000000000000000 i1|!ValueError:n must be a ' +
    'non-negative integer',
    'comb|i1 i-1000000000000000000000000000000|!ValueError:k must be a ' +
    'non-negative integer',
    'comb|i1000 i500|i2702882409454365695156146936259752754961520084465' +
    '482870073928751066254287055221938986124839245023701653626060850215' +
    '461048022097500506799175498942196995184754236654842637517333561624' +
    '640797378873443645741611194976045710449857562878805146009942194267' +
    '52366915856603136862602484428109296905863799821216320',
    'comb|i5000 i40|i95329222285864708720615907844078290157328846447149' +
    '55033921965792319455850253756238213489983236540500',
    'perm|i0 i0|i1',
    'perm|i0 i1|i0',
    'perm|i0 i2|i0',
    'perm|i0 i3|i0',
    'perm|i0 i5|i0',
    'perm|i0 i20|i0',
    'perm|i0 i21|i0',
    'perm|i0 i30|i0',
    'perm|i0 i61|i0',
    'perm|i0 i-1|!ValueError:k must be a non-negative integer',
    'perm|i1 i0|i1',
    'perm|i1 i1|i1',
    'perm|i1 i2|i0',
    'perm|i1 i3|i0',
    'perm|i1 i5|i0',
    'perm|i1 i20|i0',
    'perm|i1 i21|i0',
    'perm|i1 i30|i0',
    'perm|i1 i61|i0',
    'perm|i1 i-1|!ValueError:k must be a non-negative integer',
    'perm|i2 i0|i1',
    'perm|i2 i1|i2',
    'perm|i2 i2|i2',
    'perm|i2 i3|i0',
    'perm|i2 i5|i0',
    'perm|i2 i20|i0',
    'perm|i2 i21|i0',
    'perm|i2 i30|i0',
    'perm|i2 i61|i0',
    'perm|i2 i-1|!ValueError:k must be a non-negative integer',
    'perm|i3 i0|i1',
    'perm|i3 i1|i3',
    'perm|i3 i2|i6',
    'perm|i3 i3|i6',
    'perm|i3 i5|i0',
    'perm|i3 i20|i0',
    'perm|i3 i21|i0',
    'perm|i3 i30|i0',
    'perm|i3 i61|i0',
    'perm|i3 i-1|!ValueError:k must be a non-negative integer',
    'perm|i5 i0|i1',
    'perm|i5 i1|i5',
    'perm|i5 i2|i20',
    'perm|i5 i3|i60',
    'perm|i5 i5|i120',
    'perm|i5 i20|i0',
    'perm|i5 i21|i0',
    'perm|i5 i30|i0',
    'perm|i5 i61|i0',
    'perm|i5 i-1|!ValueError:k must be a non-negative integer',
    'perm|i20 i0|i1',
    'perm|i20 i1|i20',
    'perm|i20 i2|i380',
    'perm|i20 i3|i6840',
    'perm|i20 i5|i1860480',
    'perm|i20 i20|i2432902008176640000',
    'perm|i20 i21|i0',
    'perm|i20 i30|i0',
    'perm|i20 i61|i0',
    'perm|i20 i-1|!ValueError:k must be a non-negative integer',
    'perm|i21 i0|i1',
    'perm|i21 i1|i21',
    'perm|i21 i2|i420',
    'perm|i21 i3|i7980',
    'perm|i21 i5|i2441880',
    'perm|i21 i20|i51090942171709440000',
    'perm|i21 i21|i51090942171709440000',
    'perm|i21 i30|i0',
    'perm|i21 i61|i0',
    'perm|i21 i-1|!ValueError:k must be a non-negative integer',
    'perm|i30 i0|i1',
    'perm|i30 i1|i30',
    'perm|i30 i2|i870',
    'perm|i30 i3|i24360',
    'perm|i30 i5|i17100720',
    'perm|i30 i20|i73096577329197271449600000',
    'perm|i30 i21|i730965773291972714496000000',
    'perm|i30 i30|i265252859812191058636308480000000',
    'perm|i30 i61|i0',
    'perm|i30 i-1|!ValueError:k must be a non-negative integer',
    'perm|i61 i0|i1',
    'perm|i61 i1|i61',
    'perm|i61 i2|i3660',
    'perm|i61 i3|i215940',
    'perm|i61 i5|i713897640',
    'perm|i61 i20|i15173150289864454518117219532800000',
    'perm|i61 i21|i622099161884442635242806000844800000',
    'perm|i61 i30|i61728100869318353666597423568854669454213120000000',
    'perm|i61 i61|i5075802138772247988008568121766252272260045289880360' +
    '03099405939480985600000000000000',
    'perm|i61 i-1|!ValueError:k must be a non-negative integer',
    'perm|i62 i0|i1',
    'perm|i62 i1|i62',
    'perm|i62 i2|i3782',
    'perm|i62 i3|i226920',
    'perm|i62 i5|i776520240',
    'perm|i62 i20|i22398459951704670955315895500800000',
    'perm|i62 i21|i940735317971596180123267611033600000',
    'perm|i62 i30|i119598195434304310229032508164655922067537920000000',
    'perm|i62 i61|i3146997326038793752565312235495076408801228079725823' +
    '2192163168247821107200000000000000',
    'perm|i62 i-1|!ValueError:k must be a non-negative integer',
    'perm|i66 i0|i1',
    'perm|i66 i1|i66',
    'perm|i66 i2|i4290',
    'perm|i66 i3|i274560',
    'perm|i66 i5|i1072431360',
    'perm|i66 i20|i98924644154748233299110042009600000',
    'perm|i66 i21|i4550533631118418731759061932441600000',
    'perm|i66 i30|i1463319097078546854566985982249907752355758080000000',
    'perm|i66 i61|i4536207825645358866697743668732022938702442203239990' +
    '621107167723913925676236800000000000000',
    'perm|i66 i-1|!ValueError:k must be a non-negative integer',
    'perm|i67 i0|i1',
    'perm|i67 i1|i67',
    'perm|i67 i2|i4422',
    'perm|i67 i3|i287430',
    'perm|i67 i5|i1158917760',
    'perm|i67 i20|i141020237412087907043412187545600000',
    'perm|i67 i21|i6627951158368131631040372814643200000',
    'perm|i67 i30|i2649794040655747006918596238128211335346913280000000',
    'perm|i67 i61|i5065432071970650734479147096750758948217727126951322' +
    '8602363372917038836717977600000000000000',
    'perm|i67 i-1|!ValueError:k must be a non-negative integer',
    'perm|i68 i0|i1',
    'perm|i68 i1|i68',
    'perm|i68 i2|i4556',
    'perm|i68 i3|i300696',
    'perm|i68 i5|i1250895360',
    'perm|i68 i20|i199778669667124534978167265689600000',
    'perm|i68 i21|i9589376144021977678952028753100800000',
    'perm|i68 i30|i4741736704331336749222751162966272915883950080000000',
    'perm|i68 i61|i4920705441342917856351171465415022978268649209038427' +
    '92137244194051234413831782400000000000000',
    'perm|i68 i-1|!ValueError:k must be a non-negative integer',
    'perm|i100 i0|i1',
    'perm|i100 i1|i100',
    'perm|i100 i2|i9900',
    'perm|i100 i3|i970200',
    'perm|i100 i5|i9034502400',
    'perm|i100 i20|i1303995018204712451095685346159820800000',
    'perm|i100 i21|i104319601456376996087654827692785664000000',
    'perm|i100 i30|i779109713705780487458723249927732144035832770068480' +
    '0000000',
    'perm|i100 i61|i457528948703803383648097076518020330207509513817410' +
    '7830814699119235321729150796399148035190292480000000000000000',
    'perm|i100 i-1|!ValueError:k must be a non-negative integer',
    'perm|i200 i0|i1',
    'perm|i200 i1|i200',
    'perm|i200 i2|i39800',
    'perm|i200 i3|i7880400',
    'perm|i200 i5|i304278004800',
    'perm|i200 i20|i3925700969715068378846658669703390239129600000',
    'perm|i200 i21|i706626174548712308192398560546610243043328000000',
    'perm|i200 i30|i108669243869853867898216682944280172112877355976815' +
    '943247462400000000',
    'perm|i200 i61|i820175301651439829739598101361069939439721104055879' +
    '532825218739641173627544042818391504215373038283397809878036970995' +
    '7120000000000000000',
    'perm|i200 i-1|!ValueError:k must be a non-negative integer',
    'perm|i-1 i0|!ValueError:n must be a non-negative integer',
    'perm|i-1 i1|!ValueError:n must be a non-negative integer',
    'perm|i-1 i2|!ValueError:n must be a non-negative integer',
    'perm|i-1 i3|!ValueError:n must be a non-negative integer',
    'perm|i-1 i5|!ValueError:n must be a non-negative integer',
    'perm|i-1 i20|!ValueError:n must be a non-negative integer',
    'perm|i-1 i21|!ValueError:n must be a non-negative integer',
    'perm|i-1 i30|!ValueError:n must be a non-negative integer',
    'perm|i-1 i61|!ValueError:n must be a non-negative integer',
    'perm|i-1 i-1|!ValueError:n must be a non-negative integer',
    'perm|i1000000 i0|i1',
    'perm|i1000000 i1|i1000000',
    'perm|i1000000 i2|i999999000000',
    'perm|i1000000 i3|i999997000002000000',
    'perm|i1000000 i5|i999990000034999950000024000000',
    'perm|i1000000 i20|i99981001681407948491597207879259138195328047711' +
    '516764165639311717920196285242594173017913119299987189253799116800' +
    '0000000',
    'perm|i1000000 i21|i99979002061374320332627375935101553012564141150' +
    '562533830355998931685837881316889321134452761037601189510014040817' +
    '6640000000000',
    'perm|i1000000 i30|i99956509032307994760569468824081593885899916771' +
    '842999091971749951930957787214326292854441589058639555399533621713' +
    '786726674760602405558572387168339504617806759083009638400000000000' +
    '0',
    'perm|i1000000 i61|i99817163659041339855692004638513494989104699430' +
    '133786600084398232412594501180951947172547765284312738899690057272' +
    '568808848476762437093109951698074040288662347301925113690524085659' +
    '029199608574921269485226805750272453233623465402785291276222200940' +
    '718650908211540855032657593432229910531390556202755686273000354305' +
    '8958622611751903480768037482240409600000000000000000000',
    'perm|i1000000 i-1|!ValueError:k must be a non-negative integer',
    'perm|i2147483648 i0|i1',
    'perm|i2147483648 i1|i2147483648',
    'perm|i2147483648 i2|i4611686016279904256',
    'perm|i2147483648 i3|i9903520300447984148205797376',
    'perm|i2147483648 i5|i456719259539142372149018221270968908213177548' +
    '80',
    'perm|i2147483648 i20|i43510820521901486524015003162213559870616735' +
    '538141096475689261922126321867156048327743949060061826118169829007' +
    '507334787121064484012862910136262541952749935889517902296799726340' +
    '04029440000',
    'perm|i2147483648 i21|i93438774711629857739184848117221848061747237' +
    '830963774235511189993170087157576004705006908782548760256552501117' +
    '181490545257351233349890840926059057953193636900789311995281009110' +
    '11689308430008320000',
    'perm|i2147483648 i30|i90760290970685533208635042633380748766533050' +
    '739226342640950095661385287710549203377392472368988487027384834465' +
    '552676739731038439864270126660403183451527108960960741493313218527' +
    '765064217929249816968513969838331469486767811972215718272701127415' +
    '71315164125772600300372649574400000000',
    'perm|i2147483648 i61|i17689739214293098654694188445785797719446700' +
    '424004186611535380888894832341522276607345482724240862610382890327' +
    '897284800664256170615961376582392081333486884331194140567066846246' +
    '952149920306707895217529760949931788784246056157351688888523960669' +
    '740303324033234743000399651785948025822033110307270245600171653053' +
    '540922278088154409611186633306243257930448104937815464609075238917' +
    '137156488583916615907832466163065526812403423401324589184296015560' +
    '195263259191524978576199020643634190083242993722142897315043832479' +
    '1815139198100551417648475026791983556444093939712000000000000000',
    'perm|i2147483648 i-1|!ValueError:k must be a non-negative integer',
    'perm|i9223372036854775807 i0|i1',
    'perm|i9223372036854775807 i1|i9223372036854775807',
    'perm|i9223372036854775807 i2|i850705917302346158381735357473777254' +
    '42',
    'perm|i9223372036854775807 i3|i784637716923335094969050127519550606' +
    '919189611815754530810',
    'perm|i9223372036854775807 i5|i667495948725284399662893446578145704' +
    '38430923816483968545018819102685004747453441048290619555720',
    'perm|i9223372036854775807 i20|i19851555241898343744191901588607429' +
    '570314321885614783219645770941399477387827956030798290898594161092' +
    '102634488814593743176614553400761730834608905116963500117113994605' +
    '278922834650320248303157798054661440227678137182426906156365974684' +
    '804060775002087993656458951229991345016747092427233214136363652140' +
    '666011356804038633043500659294264737702705791284337208557438006973' +
    '906518835200000',
    'perm|i9223372036854775807 i21|i18309827950620302799996275467796390' +
    '144010507805509467854343054983197244216156316559907185636751370247' +
    '087942062716848759946558954489628103415768035132601344992143274572' +
    '946518176075666123714442044511806664866081230528613519574942509556' +
    '948855936262421423205056857297754068382030355391752871622518641072' +
    '700019364073681282154019947982044735819128548262338724897750069154' +
    '4769574617523405568988403302400000',
    'perm|i9223372036854775807 i30|i88448771443952933528890362030883229' +
    '591882524042999297978116727302524980831665818645598726520283648260' +
    '662718387356821181535334760717306365005710886624086061573794440809' +
    '093060947944339780114100040624584596929318660240194576939600198237' +
    '291961858702157875100014985605064054027799366507386542399494554640' +
    '401986877698358136807762741309728898415389484505687954203640003272' +
    '281364784352586087971436048357596458447750599435938654314229303702' +
    '804317848963723895067581093789186269749603155874990906468359609086' +
    '529439529953669990428387937389297519714877802951500035368927887360' +
    '000000',
    'perm|i9223372036854775807 i61|i72156147335604213673344668326806054' +
    '486193840808488867907941774628407400917116578220352223393851723476' +
    '924303727348084661806473032087945021285861813508615890655996606931' +
    '637373038498247716451309100890355798994831502009958248101988279487' +
    '188090450263742814221847786410837788808684998496076303177056240993' +
    '107144090055257761565018195238686007950087394971317012068511740404' +
    '493714022957987891686883373604478313936439787831817207759856734715' +
    '567070537507069126662192363356551057254471523905225756921727824677' +
    '026277805949849480238446468943178659879265835055672084881460040471' +
    '870060294535706999423520447019663304783628377809292625258821454681' +
    '303665097889532234271921586972769133173054158588379250270112278651' +
    '003421982910676461660565580663513764113709058462969115943683171802' +
    '624213943051127922312994435245843452863151704557159852472090662578' +
    '647188556521791492044241652553946457452927144520142165094328808030' +
    '005559143707063143690987163688025850009315086571532663153092324617' +
    '027524046824805371644317123888740776680081094846356006363273475575' +
    '984516836399244281687493162514418048825902727077166749743466814475' +
    '977393247321323564512248867480311388326329361367040000000000000000',
    'perm|i9223372036854775807 i-1|!ValueError:k must be a non-negative' +
    ' integer',
    'perm|i9223372036854775808 i0|i1',
    'perm|i9223372036854775808 i1|i9223372036854775808',
    'perm|i9223372036854775808 i2|i850705917302346158566202798210872770' +
    '56',
    'perm|i9223372036854775808 i3|i784637716923335095224261902710254454' +
    '433710219057887707136',
    'perm|i9223372036854775808 i5|i667495948725284400024743725444758814' +
    '69064970785532184990079358968440823683361010588789422161920',
    'perm|i9223372036854775808 i20|i19851555241898343787238100229571805' +
    '228737906533999615324306044229196732281194719653806408318058582023' +
    '799571085423573756947817781610686209308829376484160530267741957796' +
    '875288189195161459098646376101413571686234419481030454431302267666' +
    '863861170088358364963493303565937494708431394531812387370558249399' +
    '023538951868712827599331686868142262280605437074872814025731823348' +
    '432974643200000',
    'perm|i9223372036854775808 i21|i18309827950620302841684541475782912' +
    '006813501141585069952003130942988288977412435536846088151190077911' +
    '764352949764587053362091381000274964086658597274200979744821975318' +
    '569868422015054794800179997277479186302712606443402544053066597640' +
    '045358864630968261293584484802138855060594152974734696157687535169' +
    '889769050437350777552643797270525865210479932780294674073432230851' +
    '5850954323721552021025298841600000',
    'perm|i9223372036854775808 i30|i88448771443952933816579412490506083' +
    '076658238749133018448484862955042585754689390549683993016772301265' +
    '929866321772006615610209208975875659618246182988428648488070690712' +
    '106161784340307149847662711998494003253477639122924619350456784922' +
    '648169218091184884744947689936505748124708451029822708685354636662' +
    '280741978089649920914992457719867077510704360967011458250949024786' +
    '949658973237321279325926376439551461912098886609450078634358759485' +
    '176799912397327110784925700840622114860181697993131463616644992811' +
    '882193349079928438765044304831099957320997324047640965256535080960' +
    '000000',
    'perm|i9223372036854775808 i61|i72156147335604214150558963693428065' +
    '945186212221020118806772637333719223198342500415656947652277570614' +
    '774772680673864343985084861645670004305468364852057740827818762300' +
    '442878826649699023917551136789462296883408657626978105428824209381' +
    '480552350848794587030103409067633835229087898294648252770426673753' +
    '750361831525815735497605253542585680013783114938537246221457016013' +
    '317591456601916320265466143230975808696182501390974509285028709968' +
    '541302715701973978456822485294368710447273405662904248664651340036' +
    '499346817923697523714511263031039796391528487423797807669668510685' +
    '831552051301300059628473222139773669957857365842408242216926188357' +
    '051524669124689890973208679301422768367319667755516280287409172952' +
    '138592058339707953241595872180702302992383845100891722648968701885' +
    '997121567067892734747383072656206265757269416265591682416410661419' +
    '851679397576347676170547388595194928114064186121393790679789023692' +
    '707685731999655306167945481829456651605683850882129311795875434673' +
    '086091484349031872608082467372563890772911348804098687384409895343' +
    '416717395642692827122963281186451389751522629761194029354467819619' +
    '569595274171324119314261063513063180848750720450560000000000000000',
    'perm|i9223372036854775808 i-1|!ValueError:k must be a non-negative' +
    ' integer',
    'perm|i1000000000000000000000000000000 i0|i1',
    'perm|i1000000000000000000000000000000 i1|i100000000000000000000000' +
    '0000000',
    'perm|i1000000000000000000000000000000 i2|i999999999999999999999999' +
    '999999000000000000000000000000000000',
    'perm|i1000000000000000000000000000000 i3|i999999999999999999999999' +
    '999997000000000000000000000000000002000000000000000000000000000000',
    'perm|i1000000000000000000000000000000 i5|i999999999999999999999999' +
    '999990000000000000000000000000000034999999999999999999999999999950' +
    '000000000000000000000000000024000000000000000000000000000000',
    'perm|i1000000000000000000000000000000 i20|i99999999999999999999999' +
    '999981000000000000000000000000001681499999999999999999999999907945' +
    '000000000000000000000003491694599999999999999999999902605810000000' +
    '000000000000002069293362999999999999999999965774748810000000000000' +
    '000000446522675738099999999999999995371935224809000000000000000038' +
    '192205550219499999999999999749614124453245000000000000001295363698' +
    '994389599999999999994773909663748728000000000000016142973653011895' +
    '999999999999962861521265477200000000000000061011607574049177599999' +
    '999999933139026965884672000000000000043156514681763839999999999999' +
    '9878354899591168000000000000000000000000000000000',
    'perm|i1000000000000000000000000000000 i21|i99999999999999999999999' +
    '999979000000000000000000000000002061499999999999999999999999874315' +
    '000000000000000000000005332794599999999999999999999832771918000000' +
    '000000000000004017177162999999999999999999924388881550000000000000' +
    '000001131027699538099999999999999986441481710047000000000000000130' +
    '753501054039499999999999998985770013448855000000000000006303081209' +
    '929489599999999999968866635683860936000000000000120664780378037335' +
    '999999999999640002048205239280000000000000803781182264505177599999' +
    '999998712906875484901120000000000001380375975364070399999999999999' +
    '124705196323840000000000000000243290200817664000000000000000000000' +
    '0000000000000',
    'perm|i1000000000000000000000000000000 i30|i99999999999999999999999' +
    '999956500000000000000000000000009033499999999999999999999998807882' +
    '500000000000000000000112268601899999999999999999991967114912500000' +
    '000000000000453932372107499999999999999979208700370412500000000000' +
    '000786040339410826499999999999975147342514371527500000000000663446' +
    '027853454072499999999984943326248797868087500000000291893950075108' +
    '766110499999995151237631056930696197500000069125453865158066099902' +
    '499999154042555392368185216937500008877638055064811621778188999920' +
    '302530602554480862206270000609727281732304212272861779996046076127' +
    '272920062345545800021576046226868352039480597974301865239636984491' +
    '170452423456367420165871034520189911760702886068308656521953389887' +
    '610882675128075579339882258082214292663853416837885217424041287686' +
    '695100030608530233899363942393773780715796438650894254080003502799' +
    '997985980526649278463999115823800626029804545638400000000000000000' +
    '0000000000000000000',
    'perm|i1000000000000000000000000000000 i61|i99999999999999999999999' +
    '999817000000000000000000000000163754499999999999999999999904500535' +
    '000000000000000000040818485701299999999999999986366286277777000000' +
    '000000003705269100901450499999999999157597155969058675000000000163' +
    '483570552450766564099999972500821165867853368081000004057343138760' +
    '682890367852499469864437905618405843542075061820552040689921786154' +
    '461884024543653046066039972325096577535979683782807987903236265769' +
    '212844214363932273800606146804214883141286065835267367334109553808' +
    '359982087840578741350322927787415240749390730582433503296122462088' +
    '929398619338984948777710151368139120643697699034308009215255243745' +
    '073067128457558866443626450046562328855216112051875059891509893150' +
    '433955259381167118981743968622133757046534718962301768899231448887' +
    '898096481194292868104365205726494189467777318577595299300807707641' +
    '148784509978427748251984555197832113140415112245950184911821355982' +
    '191902090671921163277597241499223645167698689294807747799787956057' +
    '932923358491483450197266507362008980161194594429842015216807222065' +
    '603389346198883853925210450446540093127216252268618920834932490795' +
    '719861365363735096251242423538023554211351474244432907980834360710' +
    '322335662502299478841534952232614977563055872809488414696858618368' +
    '826397765613995608052858298194196265153748930270714808366670513026' +
    '070591461222962289658789031715461029522897204230488982848220828746' +
    '803827868871390471214319091641967670547506253682778205627489789697' +
    '947520072244311537106145249864669812680808077934970618183324304141' +
    '513665591021611924365265076660538797089522082956003160495860142609' +
    '965464333042328827437454999919053003686787902217079091544461817331' +
    '268160299783045080313470390318758313975336703466768702399306117961' +
    '415629081796130428864413239121467674945844855851196835165462288638' +
    '420840471874010529817260636124595244927769640960000000000000000000' +
    '0000000000000000000000000',
    'perm|i1000000000000000000000000000000 i-1|!ValueError:k must be a ' +
    'non-negative integer',
    'perm|i5 i1000000000000000000000000000000|i0',
    'perm|i1000000000000000000000000000000 i9223372036854775808|!Overfl' +
    'owError:k must not exceed 9223372036854775807',
    'perm|i10000000000000000000000000000000000000000 i10000000000000000' +
    '00000000000000|!OverflowError:k must not exceed 922337203685477580' +
    '7',
    'perm|i5 i1000000000000000000000000000000|i0',
    'perm|i-1000000000000000000000000000000 i1|!ValueError:n must be a ' +
    'non-negative integer',
    'perm|i1 i-1000000000000000000000000000000|!ValueError:k must be a ' +
    'non-negative integer',
    'perm|i1000 i500|i3297886364098853712202425207011626170699648569798' +
    '169281898590320909424797178175205177628641442828606425116100388965' +
    '811820268059406910964571638191464048674493231959510160630773876337' +
    '348542673006060902698612654772712864885767612974840440214546353633' +
    '972363886005212952635701939963538010202890374826284932018489614181' +
    '216198197727649930335229966358643443339064295754801324152251962483' +
    '395938690274496988107609185146475974807133980466654853576173839395' +
    '952080663634453441149497402104807214024765380034893206439625039781' +
    '594386793088302340347825453819946644875323574680652012955536891182' +
    '959455816026290077209579291807522127708404870491638795358587806780' +
    '975644058605205612517083370745142043254311005906164376194932253533' +
    '513852823895263272543031624757350050962963779105764401109235106114' +
    '784556406168920019308241348792511669413266759980886532844596283499' +
    '599910400378032898455757916024549297784488730729642813507147565842' +
    '082259370467068397779183834492055819551311925779363837836960937557' +
    '275329867922580133082848664216805023485021375824098889317071935224' +
    '179880090286522780912496630215425431315576679390467758288574982435' +
    '057080928851405383111561186074237123394470525957961694090942450714' +
    '581706103100227570084058463212654922832193358643999053704577915393' +
    '407147976903754150575597120737061212431823070152042824858166480022' +
    '274048000000000000000000000000000000000000000000000000000000000000' +
    '00000000000000000000000000000000000000000000000000000000000000000',
    'perm|i5000 i40|i77780569403173108937088911449141827963212856956959' +
    '595339155979229400243392214879153427029140799756918585684600441297' +
    '30386059129065046016000000000000',
    'perm|i0|i1',
    'perm|i5|i120',
    'perm|i20|i2432902008176640000',
    'perm|i21|i51090942171709440000',
    'perm|i50|i30414093201713378043612608166064768844377641568960512000' +
    '000000000',
    'perm|i-1|!ValueError:factorial() not defined for negative values',
    'gcd||i0',
    'gcd|i0|i0',
    'gcd|i-6|i6',
    'gcd|i0 i0|i0',
    'gcd|i0 i5|i5',
    'gcd|i4 i6|i2',
    'gcd|i-12 i18|i6',
    'gcd|i2 i3 i4|i1',
    'gcd|i-9223372036854775808|i9223372036854775808',
    'gcd|i-9223372036854775808 i0|i9223372036854775808',
    'gcd|i4611686018427387904 i3|i1',
    'gcd|i-9223372036854775808 i-9223372036854775808|i92233720368547758' +
    '08',
    'gcd|i10000000000000000000000000000000000000000 i700000000000000000' +
    '0000000000000|i1000000000000000000000000000000',
    'gcd|i-181355278996580538119226456 i0|i181355278996580538119226456',
    'gcd|i124341080603569970339069003726208|i12434108060356997033906900' +
    '3726208',
    'gcd|i17284758935756076890777330 i18123679868|i9061839934',
    'gcd|i835613236038620600 i-742616346040569516878131853842243310 i-2' +
    '581036700413115455388191664454100|i868370',
    'gcd|i27935424475931317997256 i973578452343976798494546880682544 i-' +
    '3417425426922639311906989231065036|i1947684',
    'gcd|i315338953210 i-70845787672038912168137220 i372751890089826425' +
    '|i6722785',
    'gcd|i-311318706 i-4836005991508 i-22852 i-2364|i394',
    'gcd|i-177399083306000754 i2166402330310354274 i-239029263199495664' +
    '96428755574525592|i65774',
    'gcd|i-5938364927 i7631506576299538516312322|i798919',
    'gcd|i0|i0',
    'gcd|i36175748604882814080 i0|i36175748604882814080',
    'gcd|i4087856000428222765462841136 i3714628920077079904098756 i-147' +
    '928123185499830|i251534202',
    'gcd|i-40580379 i498839744696941428021717 i-44289|i777',
    'gcd|i-36754813659252970739710211123476|i36754813659252970739710211' +
    '123476',
    'gcd|i29963512946773085664904153085842 i0|i299635129467730856649041' +
    '53085842',
    'gcd|i4665868831573805767502772 i5828301033170 i-990347|i990347',
    'gcd|i198729220454549741173711893152 i1834151955969380|i4',
    'gcd|i-802926801120709173088224864 i-51622263205404218235504 i18660' +
    '034224 i-3103381437818582127877295420445039504|i84434544',
    'gcd|i-22697843120088872581981459901253808173184 i-231285790019008|' +
    'i522089819456',
    'gcd|i6997532736223 i6092690025069532958095146772|i2341',
    'gcd|i883662142073438540452286878471227848 i-1245523319862386930853' +
    '6835750957838215104 i29752290726682797661407335120|i32877797434554' +
    '184',
    'gcd|i374794858270 i9361830766895398115|i6831095',
    'gcd|i240893864382430 i-49803603140744824185366971246030 i119801896' +
    '22100|i266049070',
    'gcd|i111684528617467747435111724553900 i-45470306538 i-27261903760' +
    '209630|i306',
    'gcd|i-7659729360030005951892635783 i323041134102741184444966586169' +
    '|i77343619',
    'gcd|i-11655345784339242457037203746542998389000|i11655345784339242' +
    '457037203746542998389000',
    'gcd|i-199205726645803725704613647733752 i8413044457553350700879051' +
    '2002746755923204224|i26259748250899912',
    'gcd|i-5646730471146853614738 i-1718973434761086309588881316598356|' +
    'i4957621133579327142',
    'gcd|i-1323979422874992143310070 i-3494220344843052499779300447033 ' +
    'i-472551541795003128 i21391267038944515162509465469721792540603776' +
    '1|i678953364647993',
    'gcd|i2477808887800442436513 i-833807519836355493932646520625539330' +
    '|i377700202690421',
    'gcd|i165517369511995852493350 i6903224701179227008875 i-1536681610' +
    '695634965 i453547124004334845|i920194955',
    'gcd|i6062835397175860410660065931163074|i6062835397175860410660065' +
    '931163074',
    'gcd|i79425376036426859949042624524 i-34310909012058988169267184182' +
    '87018 i-35346|i11782',
    'gcd|i-19279811740882219445046920 i604112531944 i-62583580579768487' +
    '9522656373615686190776 i15160688789441565060|i302056265972',
    'gcd|i-57666059765176308489643940806758799871 i74878842178448304087' +
    '|i809456557',
    'gcd|i-71237478 i25679408520975940286606271|i39',
    'gcd|i-436061257708772957394 i-202694177013447386888439076064341282' +
    '9386168 i-1127746879754688342553591506566731198950 i76623491126841' +
    '68239546691772969604769851901585523|i31147232693483782671',
    'gcd|i1098195579234403958794 i-780569609413791010944957504684 i-747' +
    '51867356833316573779425090554|i27291741278',
    'gcd|i-54320650229311848590055298614 i47751699705 i8828087758283799' +
    '8088129058084827615|i92721747',
    'gcd|i-1920690860885839498 i-4840264074576|i165278',
    'lcm||i1',
    'lcm|i0|i0',
    'lcm|i-6|i6',
    'lcm|i0 i0|i0',
    'lcm|i0 i5|i0',
    'lcm|i4 i6|i12',
    'lcm|i-12 i18|i36',
    'lcm|i2 i3 i4|i12',
    'lcm|i-9223372036854775808|i9223372036854775808',
    'lcm|i-9223372036854775808 i0|i0',
    'lcm|i4611686018427387904 i3|i13835058055282163712',
    'lcm|i-9223372036854775808 i-9223372036854775808|i92233720368547758' +
    '08',
    'lcm|i10000000000000000000000000000000000000000 i700000000000000000' +
    '0000000000000|i70000000000000000000000000000000000000000',
    'lcm|i-736022244151110920892276085297894116240 i-697516191357981966' +
    '8464 i-8758077683944 i8844415452332473448129153547657100|i18833663' +
    '561101677606709304080548589845046767857860360897515031130135283778' +
    '83600',
    'lcm|i-47808327969977799214659491374287971934972288665|i47808327969' +
    '977799214659491374287971934972288665',
    'lcm|i5619856983135524044766536 i0|i0',
    'lcm|i-23502151459654546 i-29276464879337722456 i-399805932 i-29895' +
    '711787547850442244716057458250762|i2622313267354239383211294223541' +
    '32878517492602092266634568',
    'lcm|i860328417982694546506703226462217059586405500 i-2971739254570' +
    '92281243934 i-3051846819172008188370227107312532566454700|i2533872' +
    '247211954255462025706057437127755758496022653528277594703623757091' +
    '46500',
    'lcm|i0 i592137732592 i69329572251972157778452296 i6115421228127203' +
    '6180942464|i0',
    'lcm|i392771434914504|i392771434914504',
    'lcm|i-40106339346683963560480 i662139536658244876805280 i-43990418' +
    '91096015520 i-367606170330560|i18186920433635606333730997226188917' +
    '35799817475390152522272673663680',
    'lcm|i-4392531359976762552035147184 i690019737438135302307557718860' +
    '8140602960179 i4298078978355644441321638709368244847904762 i-10793' +
    '1843709012540351950551047217514410652|i186359827110050632627567528' +
    '891265519085398499801539711602608240137092215253917914104211260195' +
    '9775706723908606256',
    'lcm|i637958005913427413387112|i637958005913427413387112',
    'lcm|i2465995532776223218860 i546676742564121473982114078 i-3600115' +
    '2246044252713901974384103322907290262 i727883197176053217470526102' +
    '37208349977|i54902316010426935424454172223073312976371025308613289' +
    '4644246813270934912901942540',
    'lcm|i-5218331693160062214382867876065|i521833169316006221438286787' +
    '6065',
    'lcm|i-258863440638204748795871091 i110685324672567058696626|i95507' +
    '94657632494090978538355622189185264257546322',
    'lcm|i-2332131866651332109237950164 i746994214060399966738494384 i4' +
    '465686286996033342584609203232|i6635723794367197274996243825280158' +
    '4070093183381525155552',
    'lcm|i0 i81829231164500747852423785645272|i0',
    'lcm|i346851048231882649254943559808 i-5886593271576274357593|i3134' +
    '41370556061782163866161342527145088',
    'lcm|i-11000214120864177740454679931116100 i-178898324772416 i-1082' +
    '0463191880 i-10167251366190019047296490|i6152077108618081058074745' +
    '2568916167383189349505600',
    'lcm|i-105342085039816110920386755129968418943888047425 i4095826174' +
    '94175314164816 i9699356378669047645370209749571272242252786790|i42' +
    '180286153061909663499783159617496144604010225880375732592596155720' +
    '34394800',
    'lcm|i706607233179033|i706607233179033',
    'lcm|i-86717551499495892 i0|i0',
    'lcm|i-70528568236745250429234 i52975345052522790363606615861277731' +
    '3|i373866091531865250809590540382344539028025410159578',
    'lcm|i-10654088586018047930013979474930151676 i-2848057526881177195' +
    '329 i0|i0',
    'lcm|i227664697119505475200|i227664697119505475200',
    'lcm|i-31142422677198 i-350964430669734 i3943366308|i24433407579947' +
    '168038000126358814804',
    'lcm|i-1476156421974742664661257150995640|i147615642197474266466125' +
    '7150995640',
    'lcm|i-1001853044266743198606424563065281350733 i201532376037022683' +
    '895903131721624300136426484408 i-180618807079072569215110036522950' +
    '3832282180393585 i-22878402444657855087450449860374561|i5783433236' +
    '120341719567377403324348963241428487952874636981115595448366728317' +
    '802999076859385294320055090862840',
    'lcm|i-51370954905943800 i-37186212547220067853243200 i-33489795980' +
    '59200 i-2175309604041765004800|i1452384905127851001747996776191104' +
    '00',
    'lcm|i0 i229692869148957626665044|i0',
    'lcm|i-603034845076370699395117505760|i6030348450763706993951175057' +
    '60',
    'lcm|i-5926390298777025 i-19768068695474325477305285 i1909598066010' +
    '5728224062511|i662913954953746950926895806665698322616325',
    'lcm|i451896872630811240 i7222770583931020|i42825814722349350403560',
    'lcm|i245899858637254016452 i-396875885241409592 i69964338991674398' +
    '97295282397147558067660860 i2264958126955079646176403982355449252|' +
    'i31779454737379702263692604688583954603889512413047835598947031374' +
    '2316549480',
    'lcm|i-689891942118480 i-3121078941533180 i615494345386698658517060' +
    '|i1395771298897705828686941371440',
    'lcm|i-186387024615593721554738748609912974820 i-454008024246323439' +
    '9215967630 i36672772437748077043954564470|i48237030394010830256928' +
    '907470097201030345325868675844658793580020',
    'lcm|i289991163822290354037438 i-5585635674892991485799308676520 i-' +
    '24317112490902969985128206754|i33385697094345426954262090147024110' +
    '279320199013453070040',
    'lcm|i5926527138248355 i6538517217548858417390815203154403430 i-144' +
    '2563490935731003018832937343090 i-16576978114891990391322172579729' +
    '1700710460|i331546240576661587514252872674159567939040382033569822' +
    '025122482094557799929214435020',
    'lcm|i-19033011697334756225141820550 i0|i0',
    'lcm|i2924940743976255041170602224 i-13330408054525884952|i57228650' +
    '320461572441179378205896525616',
    'lcm|i40313735537673927412160 i11158003958166912|i94101624359406335' +
    '0189847636693120',
    'lcm|i142544181785752395938967841134410 i-4055141407142740076814955' +
    '4339441831693383599130|i282631775146872218279591335046218061135135' +
    '9330709498008983330',
    'isqrt|i0|i0',
    'isqrt|i1|i1',
    'isqrt|i2|i1',
    'isqrt|i3|i1',
    'isqrt|i4|i2',
    'isqrt|i15|i3',
    'isqrt|i16|i4',
    'isqrt|i17|i4',
    'isqrt|i9223372036854775807|i3037000499',
    'isqrt|i18446744073709551615|i4294967295',
    'isqrt|i18446744073709551616|i4294967296',
    'isqrt|i10000000000000000000000000000000000000000|i1000000000000000' +
    '00000',
    'isqrt|i9999999999999999999999999999999999999999|i99999999999999999' +
    '999',
    'isqrt|i-1|!ValueError:isqrt() argument must be nonnegative',
    'isqrt|i-1000000000000000000000000000000|!ValueError:isqrt() argume' +
    'nt must be nonnegative',
    'isqrt|i90552356343935261321686896179566958242681644873293285369599' +
    '4924045699944342527323384752985462716239704557724558497|i951590018' +
    '568581147566001706644740242520288111928096692157',
    'isqrt|i6138881352|i78351',
    'isqrt|i85844601795461502842143469537597252906149053707606741686813' +
    '44573150161196144974152208984|i92652361974998512631492722134391437' +
    '969452365',
    'isqrt|i605089365937648727415042550393311092|i777874903784438033',
    'isqrt|i77910469191176658975129657554117612432641586675467086928|i8' +
    '826690727060547632129922678',
    'isqrt|i13932167877802981874123843935147608608819946805142654329914' +
    '457771928923747122|i118034604577653336052368453249172120596',
    'isqrt|i87122000277833207613152464421721371534674449350568326378395' +
    '42920294331208542998904239|i29516436146295373444293686964982208654' +
    '44669',
    'isqrt|i2950667280295973381403783538|i54320044921704',
    'isqrt|i8606608483741774859|i2933702180',
    'isqrt|i20961378715032042734139697311682909640711942332415213876266' +
    '45047436678|i45783598280423572157616248394572267',
    'isqrt|i36988769781956848012094323150794039320108836470025070710993' +
    '24317227039580562603530088887284793580036088|i19232464683954796752' +
    '16808494242822028487691591592815',
    'isqrt|i39763784088762293395064730851929033824844833669735148898167' +
    '953950673189938066374|i6305853161053014354837584865394726281275',
    'isqrt|i43266|i208',
    'isqrt|i56125338916508191517722539341149231596139600654947378609033' +
    '17596343952636787877190487601967084843817471829879855347886|i74916' +
    '846514324260842766983561055894587535731817574383824485',
    'isqrt|i99926059503250547967375508628125961448625095579089371028|i9' +
    '996302291510123593165920323',
    'isqrt|i97164801345660427724663615788945404916039539489|i3117126903' +
    '82763254807104',
    'isqrt|i223691307661161|i14956313',
    'isqrt|i69879242818596570519277126811458279517713835737058426673751' +
    '2121911|i835938052840020978305181891708997',
    'isqrt|i75002439852082764176639938075352740547838657730515971933618' +
    '3258410273287991772321937474|i273865733256431269389374358409978326' +
    '33183637',
    'isqrt|i504943243279304360704707374924216028186396072470003285658|i' +
    '22470942198299215079237191611',
    'isqrt|i14251520473845500533|i3775118603',
    'isqrt|i50238076713411132765556164055846737868428|i2241385212617660' +
    '07854',
    'isqrt|i818067677056099494791|i28601882404',
    'isqrt|i66152920062339036985445024745904989269184244638394798858067' +
    '7027452354358532124317067147049163708606696785558315265753126|i813' +
    '344453859120115076485851026032387182996338720964319327832',
    'isqrt|i826169150082490215463802466676293|i28743158317806521',
    'isqrt|i27282783942831698661359294225527734268263133105434449957407' +
    '0566|i16517501004338307186867191138891',
    'isqrt|i58858568617719428321490484730468210830015146645686049849294' +
    '02075115|i2426078494561118447438451791698517',
    'isqrt|i1258603|i1121',
    'isqrt|i18888097103418495746293476657231236878346662764397975412814' +
    '74034018174463315653767526156967221079|i13743397361430868468351095' +
    '61288967047940573522829',
    'isqrt|i57439585128978751976559254714987656456004175564058834|i2396' +
    '65569343989734416607663',
    'isqrt|i0|i0',
    'isqrt|i51491867677315915866050666962493128452389242050896360286879' +
    '1579994629071792149666093205872577539391336010|i226918196003132185' +
    '71956401498783131456334940529290392',
    'isqrt|i458806989003165454624767|i677352927950',
    'isqrt|i32300969492496739778178826519174760107146814878564746376626' +
    '6506137681435652356898257781443285868240|i179724704736151228370531' +
    '06368652853889214129348879',
    'isqrt|i749959939242212881485770147933325490680390641457260|i273853' +
    '96459467459779939343',
    'isqrt|i301087251626555440066725625476772753851607267058|i548714180' +
    '267427971330363',
    'isqrt|i25865602670370522892958427012413420676651|i1608278665852734' +
    '70427',
    'isqrt|i71147090773324420732935136093670444112409818726843807412918' +
    '2304860739670251534530769501753785965201758271476|i843487348887488' +
    '772707539793030048633585871869357681968',
    'isqrt|i56863228504611082142617841403786434990003307988811860023624' +
    '8961991041250753468645041020465350909783790051136872664|i754077108' +
    '156792425398487596957739798820671415877773934771',
    'isqrt|i80367263332664798651393604130894033787854477872001934629916' +
    '67545191516222|i2834912050358261090500322471048603276',
    'log|i1|f0000000000000000',
    'log|i2|f3fe62e42fefa39ef',
    'log|i8|f4000a2b23f3bab73',
    'log|i10|f40026bb1bbb55516',
    'log|i1000|f401ba18a998fffa0',
    'log|i10000000000000000000000|f40495414621954fe',
    'log|i1000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '0000000000|f408cc845b54b54f1',
    'log|i1797693134862315907729305190789024733617976978942306572734300' +
    '811577326758055009631327084773224075360211201138798713933576587897' +
    '688144166224928474306394741243777678934248654852763022196012460941' +
    '194530829520850057688381506823424628814739131105408272371633505106' +
    '84586298239947245938479716304835356329624224137216|f40862e42fefa39' +
    'ef',
    'log|i1797693134862315907729305190789024733617976978942306572734300' +
    '811577326758055009631327084773224075360211201138798713933576587897' +
    '688144166224928474306394741243777678934248654852763022196012460941' +
    '194530829520850057688381506823424628814739131105408272371633505106' +
    '84586298239947245938479716304835356329624224137215|f40862e42fefa39' +
    'ef',
    'log|i1797693134862315807937289714053034150799341327100378269361737' +
    '789804449682927647509466490179775872070963302864166928879109465555' +
    '478519404026306574886715058206819089020007083836762738548458177115' +
    '317644757302700698555713669596228429148198608349364752927190741684' +
    '44365510704342711559699508093042880177904174497792|f40862e42fefa39' +
    'ef',
    'log|i1797693134862315857833297452421029442208659153021342421048019' +
    '300690888220491328570396787476499973715587252001482821406343026726' +
    '583331785125617524596554899725298383977127869344762880372235319028' +
    '256087793411775378122047588209826528981468869727386512649412123395' +
    '64475904472144978749089612198939118253764199317504|f40862e42fefa39' +
    'ef',
    'log|i1412467032139426036835209667016147333668896175184541116813688' +
    '085857118169842707512558089126316711526373356032084313660827642038' +
    '380699793383359711857266399234310517778518653990118779996451317070' +
    '693734982126313237525531112153728440359509005359548607334184534055' +
    '755667368015655874054646996404990508496994723579009056175713766182' +
    '282164342131815209915566771264986517822041740618309392391768613413' +
    '832940182402258386927255961470051442432810752756294953390938131989' +
    '667356336063296910238424541258358886568731339812872409800088380736' +
    '682218042644329108940307890202194405781984882673397682388722799021' +
    '574203072475705104238458688725967358918058187277964357530185180866' +
    '413560128513025467268230092502183280182519073402454498631832656379' +
    '878621985110463629854619495872811191399072280043859428809539588165' +
    '545676252960869168857748289344499413624165886753269403325611036645' +
    '569826222068344742198110818724049295034819913767403798259987914118' +
    '798027175838854985751152994717434692411170702303981033786152327937' +
    '102909926564448428955118303557331520208041579200900418119518804567' +
    '055154683494461827317423276859892776076207095258783187664883683489' +
    '650154749978641197654414333569280123441117657353363935578792149370' +
    '043475682086659587177640592935928875142928435570470891648764831166' +
    '156918862038129975556901718921697337552244690324750787978309013215' +
    '799401273372106943772834399222802740607982347867404348934581201983' +
    '411010338125067200466098911607002840021009804529640397887043353026' +
    '19337597862052192280371481132164147186514169090917191909376|f40ab1' +
    '378c84073b8',
    'log|i1412467032139426036835209667016147333668896175184541116813688' +
    '085857118169842707512558089126316711526373356032084313660827642038' +
    '380699793383359711857266399234310517778518653990118779996451317070' +
    '693734982126313237525531112153728440359509005359548607334184534055' +
    '755667368015655874054646996404990508496994723579009056175713766182' +
    '282164342131815209915566771264986517822041740618309392391768613413' +
    '832940182402258386927255961470051442432810752756294953390938131989' +
    '667356336063296910238424541258358886568731339812872409800088380736' +
    '682218042644329108940307890202194405781984882673397682388722799021' +
    '574203072475705104238458688725967358918058187277964357530185180866' +
    '413560128513025467268230092502183280182519073402454498631832656379' +
    '878621985110463629854619495872811191399072280043859428809539588165' +
    '545676252960869168857748289344499413624165886753269403325611036645' +
    '569826222068344742198110818724049295034819913767403798259987914118' +
    '798027175838854985751152994717434692411170702303981033786152327937' +
    '102909926564448428955118303557331520208041579200900418119518804567' +
    '055154683494461827317423276859892776076207095258783187664883683489' +
    '650154749978641197654414333569280123441117657353363935578792149370' +
    '043475682086659587177640592935928875142928435570470891648764831166' +
    '156918862038129975556901718921697337552244690324750787978309013215' +
    '799401273372106943772834399222802740607982347867404348934581201983' +
    '411010338125067200466098911607002840021009804529640397887043353026' +
    '19337597862052192280371481132164147186514169090917191909375|f40ab1' +
    '378c84073b8',
    'log|i0|!ValueError:math domain error',
    'log|i-1|!ValueError:math domain error',
    'log|i-100000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '00000000000|!ValueError:math domain error',
    'log|i7194980352795563766581913927705721220408808973335764638083562' +
    '633739867733386576146494082031871031822870240576229352402746893035' +
    '242624997966971586549519679239758772868539179168212235967448578128' +
    '900792977970568498171015307446022267603749844444618387127553112173' +
    '004808339120258938657351063592791384180838573192740509177672584738' +
    '042269383009018931160593657605652825659906172227811904452671070401' +
    '671453242752971761910051136417313762220300767808123192686665382417' +
    '736579134012821293562951502228812852657694960847972982342168771623' +
    '635924942707889810207574655737375287877276252562368474508002694068' +
    '927936644912378585516760347365559099461|f409696c6e60ad784',
    'log|i8207845663613150116969614866228512597743615196530716541291062' +
    '070288805657764037835199760934677548697538129184667886603791143950' +
    '040716048288113098504308402885458084374758137023114724591310614314' +
    '084112236570053102051513861894002960262785493409326393603364222148' +
    '306737621762284202105819294773958252969207132155329797556533724394' +
    '923742171581708389447228144370691323973801228299448141962763391609' +
    '153449727153792192106773091047412755988384384775841734712350171096' +
    '870173024205354146831691868054391923962547414661321785089146125876' +
    '3042730427|f40932c5249e17ca9',
    'log|i6035098654966436564214057152424030065830248938280004218364356' +
    '651503713445285989618053757813636860932911575398213724001359064153' +
    '491932045506847849060055520668294995480622943836750730488020668700' +
    '838838637884562364194124187100624707605277980300302341765766799292' +
    '526580920090054021552809546409374040499429650678469017954733154475' +
    '288722468122469694996072589394963522731706770863413477548022906195' +
    '627574445611793374591009543512769570368115479347041255170|f40901c3' +
    '6676364a0',
    'log|i942305594740716107094|f404825be03e9f2bd',
    'log|i9012489420524641573728885488537673489282655553462688397013919' +
    '149955373980768110788488766604996693591200852927486050388471411733' +
    '155374680962550437698264162021711240883201420456287802776317384|f4' +
    '07b5631f23c58ba',
    'log|i8062479043792782141905254389699737400175569151802055571743087' +
    '799934423650536979843564584678384476626564457936525044242858772070' +
    '883432070886243525007020614954564725172756408339832913031403159307' +
    '794261808815667570468067424203803980833301443831793298465536852206' +
    '762718555728128798582252398270462974909816504304845168365393009148' +
    '214122948796502594363135432|f4089525b5155343e',
    'log|i9328289656467374023752597873649143040767182738855720363466046' +
    '145127764678571879079603462361140526487908862619770171415704721800' +
    '732795286658587521727599778264487689376556606572951919877609211385' +
    '54223558307262299461661260782565335385653011149703|f40817bab4da49c' +
    'b6',
    'log|i2750303631034672139740978590230827394653237522471487293276119' +
    '966083269723535524679759043013050101277908910107759904196816353366' +
    '258523893247729552438966718291520249301577346962110811376253610156' +
    '716511459125174972679838676310140751602247151446568867581652038229' +
    '0803228|f40831992f7690ca3',
    'log|i3404508221941465612901393454361677431597035227067962238629854' +
    '8137691504046731|f4066071714de92f6',
    'log|i8190376678556074599367888827857125876130130533656933476763251' +
    '093258265640886799178036383492863690670086746960958657486666761094' +
    '452533490128554883964069156811612575707470227902643057063594871441' +
    '539279581905111936335579799644895756547282739620348621754910186784' +
    '519311316148540303509137942617696718816487704019350027984049307798' +
    '628092544894978840478041643626451066077892074162434036072282269169' +
    '437190535814854508174914980141150974977738959173521019216947095768' +
    '515884581952547352945891778863964562425395234600655314575528324717' +
    '11540251507309672443318788489253833407211383104|f40948118736c3a84',
    'log2|i1|f0000000000000000',
    'log2|i2|f3ff0000000000000',
    'log2|i8|f4008000000000000',
    'log2|i10|f400a934f0979a371',
    'log2|i1000|f4023ee7b471b3a95',
    'log2|i10000000000000000000000|f405245465683a05e',
    'log2|i100000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '00000000000|f4094c315bf6707b1',
    'log2|i179769313486231590772930519078902473361797697894230657273430' +
    '081157732675805500963132708477322407536021120113879871393357658789' +
    '768814416622492847430639474124377767893424865485276302219601246094' +
    '119453082952085005768838150682342462881473913110540827237163350510' +
    '684586298239947245938479716304835356329624224137216|f4090000000000' +
    '000',
    'log2|i179769313486231590772930519078902473361797697894230657273430' +
    '081157732675805500963132708477322407536021120113879871393357658789' +
    '768814416622492847430639474124377767893424865485276302219601246094' +
    '119453082952085005768838150682342462881473913110540827237163350510' +
    '684586298239947245938479716304835356329624224137215|f4090000000000' +
    '000',
    'log2|i179769313486231580793728971405303415079934132710037826936173' +
    '778980444968292764750946649017977587207096330286416692887910946555' +
    '547851940402630657488671505820681908902000708383676273854845817711' +
    '531764475730270069855571366959622842914819860834936475292719074168' +
    '444365510704342711559699508093042880177904174497792|f4090000000000' +
    '000',
    'log2|i179769313486231585783329745242102944220865915302134242104801' +
    '930069088822049132857039678747649997371558725200148282140634302672' +
    '658333178512561752459655489972529838397712786934476288037223531902' +
    '825608779341177537812204758820982652898146886972738651264941212339' +
    '564475904472144978749089612198939118253764199317504|f4090000000000' +
    '000',
    'log2|i141246703213942603683520966701614733366889617518454111681368' +
    '808585711816984270751255808912631671152637335603208431366082764203' +
    '838069979338335971185726639923431051777851865399011877999645131707' +
    '069373498212631323752553111215372844035950900535954860733418453405' +
    '575566736801565587405464699640499050849699472357900905617571376618' +
    '228216434213181520991556677126498651782204174061830939239176861341' +
    '383294018240225838692725596147005144243281075275629495339093813198' +
    '966735633606329691023842454125835888656873133981287240980008838073' +
    '668221804264432910894030789020219440578198488267339768238872279902' +
    '157420307247570510423845868872596735891805818727796435753018518086' +
    '641356012851302546726823009250218328018251907340245449863183265637' +
    '987862198511046362985461949587281119139907228004385942880953958816' +
    '554567625296086916885774828934449941362416588675326940332561103664' +
    '556982622206834474219811081872404929503481991376740379825998791411' +
    '879802717583885498575115299471743469241117070230398103378615232793' +
    '710290992656444842895511830355733152020804157920090041811951880456' +
    '705515468349446182731742327685989277607620709525878318766488368348' +
    '965015474997864119765441433356928012344111765735336393557879214937' +
    '004347568208665958717764059293592887514292843557047089164876483116' +
    '615691886203812997555690171892169733755224469032475078797830901321' +
    '579940127337210694377283439922280274060798234786740434893458120198' +
    '341101033812506720046609891160700284002100980452964039788704335302' +
    '619337597862052192280371481132164147186514169090917191909376|f40b3' +
    '880000000000',
    'log2|i141246703213942603683520966701614733366889617518454111681368' +
    '808585711816984270751255808912631671152637335603208431366082764203' +
    '838069979338335971185726639923431051777851865399011877999645131707' +
    '069373498212631323752553111215372844035950900535954860733418453405' +
    '575566736801565587405464699640499050849699472357900905617571376618' +
    '228216434213181520991556677126498651782204174061830939239176861341' +
    '383294018240225838692725596147005144243281075275629495339093813198' +
    '966735633606329691023842454125835888656873133981287240980008838073' +
    '668221804264432910894030789020219440578198488267339768238872279902' +
    '157420307247570510423845868872596735891805818727796435753018518086' +
    '641356012851302546726823009250218328018251907340245449863183265637' +
    '987862198511046362985461949587281119139907228004385942880953958816' +
    '554567625296086916885774828934449941362416588675326940332561103664' +
    '556982622206834474219811081872404929503481991376740379825998791411' +
    '879802717583885498575115299471743469241117070230398103378615232793' +
    '710290992656444842895511830355733152020804157920090041811951880456' +
    '705515468349446182731742327685989277607620709525878318766488368348' +
    '965015474997864119765441433356928012344111765735336393557879214937' +
    '004347568208665958717764059293592887514292843557047089164876483116' +
    '615691886203812997555690171892169733755224469032475078797830901321' +
    '579940127337210694377283439922280274060798234786740434893458120198' +
    '341101033812506720046609891160700284002100980452964039788704335302' +
    '619337597862052192280371481132164147186514169090917191909375|f40b3' +
    '880000000000',
    'log2|i0|!ValueError:math domain error',
    'log2|i-1|!ValueError:math domain error',
    'log2|i-10000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000|!ValueError:math domain error',
    'log2|i227221600638748114922473265639812897882271892776063998226521' +
    '2628393412506237169364889019886517146979691685|f4075dfc8e89a8c62',
    'log2|i108543407456380992478721624593468766350207887734609645654266' +
    '066128035874602569750431701097237146822789990086371118774562305602' +
    '503495638994353667625647686543964417454010210123823048200271657185' +
    '001336383824392063090510977554484613355217005083926949356690890818' +
    '819093220094565685068695380198786328633622986244003154241608365669' +
    '453304848156705355264830776106871027047198697755316048284779858473' +
    '770008245555421558794121871616813994328450193094203678086867279624' +
    '704338608220762785527513152641773584017953803964431403951842613595' +
    '26824252004381209205816|f409c3cfd1663cf7d',
    'log2|i414236942821245614173591581480245086728823703800723929612717' +
    '6044198593834594884176485|f4071917a89670831',
    'log2|i379422521711394336346814397440384408834533725101184426016671' +
    '0960212432504461465923768205736902444298685592494270|f40772a86724c' +
    'e5c9',
    'log2|i528244006324588481020694752670081263158882648672766612451455' +
    '308103097203447448246083582266304992504405372470009221970137018123' +
    '447301214937710248906637391928354447445797222552516233748469712065' +
    '798540815161390772448404449205636874629668057640977622322732623407' +
    '303474182236804431026967396058980155365675678928594979429054950592' +
    '358688251133503411876183285421580596547583123247194603879588490220' +
    '775089606426824021586751195588820274746857443829971254050191449452' +
    '741986267013198791946067610183050168392618721566393531370632806576' +
    '962096283924165118563385740700992474114228676653317980990491166002' +
    '189871111315988794445816315226362637766016423941134574025358709701' +
    '769013715124854727322332528906428694784727527804725781593186711151' +
    '413414093933128971778|f40a339418885c69a',
    'log2|i480476694311655223941886585511365865013080824571480820518694' +
    '137582368713081977406877591584092148066452708440411340113786169212' +
    '129691299816999395530083191332074142680912278338409632978630914542' +
    '810271892970410586666262011533048291764211327768520409572163795260' +
    '597271398089015919221505782251667819854850451741374971136477255226' +
    '431516439699131284221116755330544632771724364338220378462337848880' +
    '848931775309870022274658396324243174087|f40964032e236fe9c',
    'log2|i179311555764573072764917013491387286894490076610970453919567' +
    '014243537439725270693918110165982272133185167288255846849568381604' +
    '655713901719244807854413458354266715691538878092759936830963698979' +
    '763868968403739269171904021693271805625922976101001141405375800453' +
    '989948025261039039479089097897009512226250497392399843398391831581' +
    '1139518088|f40914c2d97b7513d',
    'log2|i311594911868791047112533026848363679610703431399594119275733' +
    '123359988625796976790731818738455228238171217856873495124760281993' +
    '951832393906589162478452782938564670538181851057132083356999028105' +
    '665173073112444370948359418506840043478447053381962407503173876910' +
    '958837497577110386660172359340549572059673733647448480112151952562' +
    '927380335048254344312161293771798017036698762694960180627328319074' +
    '7543406242251|f4094e4381487f8eb',
    'log2|i372049020934082583447760759468458829774009369646648475113016' +
    '624850470631887549901441830178509322716438263567727924406029273925' +
    '184794597828951372832375379470638757925183495352281749935215560856' +
    '210991960852509214661789138526087887410816936294091996170637653394' +
    '863756555915051690563507825960177030405117790234447659651440198118' +
    '665821736078383068897871015754559808599093310352420885341537219273' +
    '550455933698389917375296525065481914287603594393108336691208985623' +
    '5740282856|f40982a5e44264b1a',
    'log2|i963184602155350258744622009645698733251210736423113318520234' +
    '016900432893587189976266202483330960950517324529420405985607359030' +
    '264888775597356618967663503599863142644302179245303063837632825276' +
    '885461383620060324051341808567369628272434894268317645389472078840' +
    '216454328001552210218976980527754629161045530385344711208296668996' +
    '60092550|f40913b4dd60549c0',
    'log10|i1|f0000000000000000',
    'log10|i2|f3fd34413509f79ff',
    'log10|i8|f3fece61cf8ef36fe',
    'log10|i10|f3ff0000000000000',
    'log10|i1000|f4008000000000000',
    'log10|i10000000000000000000000|f4036000000000000',
    'log10|i10000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000|f4079000000000000',
    'log10|i17976931348623159077293051907890247336179769789423065727343' +
    '008115773267580550096313270847732240753602112011387987139335765878' +
    '976881441662249284743063947412437776789342486548527630221960124609' +
    '411945308295208500576883815068234246288147391311054082723716335051' +
    '0684586298239947245938479716304835356329624224137216|f40734413509f' +
    '79ff',
    'log10|i17976931348623159077293051907890247336179769789423065727343' +
    '008115773267580550096313270847732240753602112011387987139335765878' +
    '976881441662249284743063947412437776789342486548527630221960124609' +
    '411945308295208500576883815068234246288147391311054082723716335051' +
    '0684586298239947245938479716304835356329624224137215|f40734413509f' +
    '79ff',
    'log10|i17976931348623158079372897140530341507993413271003782693617' +
    '377898044496829276475094664901797758720709633028641669288791094655' +
    '554785194040263065748867150582068190890200070838367627385484581771' +
    '153176447573027006985557136695962284291481986083493647529271907416' +
    '8444365510704342711559699508093042880177904174497792|f40734413509f' +
    '79ff',
    'log10|i17976931348623158578332974524210294422086591530213424210480' +
    '193006908882204913285703967874764999737155872520014828214063430267' +
    '265833317851256175245965548997252983839771278693447628803722353190' +
    '282560877934117753781220475882098265289814688697273865126494121233' +
    '9564475904472144978749089612198939118253764199317504|f40734413509f' +
    '79ff',
    'log10|i14124670321394260368352096670161473336688961751845411168136' +
    '880858571181698427075125580891263167115263733560320843136608276420' +
    '383806997933833597118572663992343105177785186539901187799964513170' +
    '706937349821263132375255311121537284403595090053595486073341845340' +
    '557556673680156558740546469964049905084969947235790090561757137661' +
    '822821643421318152099155667712649865178220417406183093923917686134' +
    '138329401824022583869272559614700514424328107527562949533909381319' +
    '896673563360632969102384245412583588865687313398128724098000883807' +
    '366822180426443291089403078902021944057819848826733976823887227990' +
    '215742030724757051042384586887259673589180581872779643575301851808' +
    '664135601285130254672682300925021832801825190734024544986318326563' +
    '798786219851104636298546194958728111913990722800438594288095395881' +
    '655456762529608691688577482893444994136241658867532694033256110366' +
    '455698262220683447421981108187240492950348199137674037982599879141' +
    '187980271758388549857511529947174346924111707023039810337861523279' +
    '371029099265644484289551183035573315202080415792009004181195188045' +
    '670551546834944618273174232768598927760762070952587831876648836834' +
    '896501547499786411976544143335692801234411176573533639355787921493' +
    '700434756820866595871776405929359288751429284355704708916487648311' +
    '661569188620381299755569017189216973375522446903247507879783090132' +
    '157994012733721069437728343992228027406079823478674043489345812019' +
    '834110103381250672004660989116070028400210098045296403978870433530' +
    '2619337597862052192280371481132164147186514169090917191909376|f409' +
    '7849993eaac6b',
    'log10|i14124670321394260368352096670161473336688961751845411168136' +
    '880858571181698427075125580891263167115263733560320843136608276420' +
    '383806997933833597118572663992343105177785186539901187799964513170' +
    '706937349821263132375255311121537284403595090053595486073341845340' +
    '557556673680156558740546469964049905084969947235790090561757137661' +
    '822821643421318152099155667712649865178220417406183093923917686134' +
    '138329401824022583869272559614700514424328107527562949533909381319' +
    '896673563360632969102384245412583588865687313398128724098000883807' +
    '366822180426443291089403078902021944057819848826733976823887227990' +
    '215742030724757051042384586887259673589180581872779643575301851808' +
    '664135601285130254672682300925021832801825190734024544986318326563' +
    '798786219851104636298546194958728111913990722800438594288095395881' +
    '655456762529608691688577482893444994136241658867532694033256110366' +
    '455698262220683447421981108187240492950348199137674037982599879141' +
    '187980271758388549857511529947174346924111707023039810337861523279' +
    '371029099265644484289551183035573315202080415792009004181195188045' +
    '670551546834944618273174232768598927760762070952587831876648836834' +
    '896501547499786411976544143335692801234411176573533639355787921493' +
    '700434756820866595871776405929359288751429284355704708916487648311' +
    '661569188620381299755569017189216973375522446903247507879783090132' +
    '157994012733721069437728343992228027406079823478674043489345812019' +
    '834110103381250672004660989116070028400210098045296403978870433530' +
    '2619337597862052192280371481132164147186514169090917191909375|f409' +
    '7849993eaac6b',
    'log10|i0|!ValueError:math domain error',
    'log10|i-1|!ValueError:math domain error',
    'log10|i-1000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '0000000000000|!ValueError:math domain error',
    'log10|i25647367455859686583025811525994446930455651236425714465647' +
    '164360605160128889006452220079526588432963415861618612579574960359' +
    '243233493757227853377914971297945770420457939459153966564244952682' +
    '181229144911597319017190017801356067875107717656949436597746642941' +
    '737817189411653984959328680158215781996631961171418689231361900072' +
    '678197742832072966671756720893229935343340518309958873842435189401' +
    '077446934934317809431506066168200658401783052777235084158682289108' +
    '012165831523060410808417125205004972970749683334509771309597258599' +
    '8259778642080472615522905903994188218109338949072453780784713|f408' +
    '22b45b83a7a10',
    'log10|i80468151243016037553429600428775932201386757877350321226734' +
    '688573625186936603476330295622169158155626865197657819881203486797' +
    '353519761306116013642319248208264692116570129236581683913272425884' +
    '069306663169190503251457900207834421822090469946980369286820382469' +
    '820967084013862595166963950085547078962966301684547339047265445812' +
    '314041689175926684476903639893691900050430138879633940987613987595' +
    '303124915778034890143870763903719318163774785291826411791271778653' +
    '461859533798686864004437808168912603881850709840144194447165147387' +
    '174371659014374364934346290438739000939239970554500361395718013859' +
    '702201056643456165946287193336126178445963640186818320877538580459' +
    '6848673386268232392087066|f40852f3eb7cedbe6',
    'log10|i37068672797377073759295076771064845178999996598833162583386' +
    '491683556127122025348211136842756471093388080908590095757532700733' +
    '806343744861214870272803877391103617172974647092655999106630817224' +
    '572710912710628376250111585299661844594581129210846039980990216493' +
    '034757860421352391476707010620810406387481753649505615377838307896' +
    '996146260155467634046698145597547271478313501459846808184852751388' +
    '410128025194963781872397883994530568740509595790409621645837268544' +
    '554030718203676568962453664936949147633010588714474867705748300486' +
    '7168740690171903|f4080c48d538fb4a3',
    'log10|i77568193445587563825088068599966218246262618348169238286181' +
    '772004391424443719999163355315628436141454653466918068421606228921' +
    '605817571581293138918268765484636420083331356388639449740511998733' +
    '576843706550050444657347378503808312302678364073266095116163920504' +
    '010539952985199764205718818698694502956294975455505063206687031786' +
    '850916990222233213748742209732105523619646383173418676759743334874' +
    '251892151577225452437487320346176897940899811968669653475302915223' +
    '776346779359331645119729708637357000002655207687871808286425343177' +
    '222813951822144598713662382959840667787437891033433830795381105747' +
    '177073373299168778974426245213230874862458566739052022849580243958' +
    '121142196733513564370873783731126340058459848495618399966334608561' +
    '335355144260746433675195162827386010310533135576737417168334159727' +
    '051179605665296309662891035333137196975592319574258156358259346304' +
    '869343051433449249628324725767|f408b871e1279c051',
    'log10|i23519210073311365831765046357465157493550223608896312251782' +
    '713454045069191965422131537521362660575982397163104394542738970015' +
    '550463469250457073821043036143304271348815175832222151674583857362' +
    '653867099223140422762071869663958726859083738948150988673310623765' +
    '4977990090091870275871|f407165f158f63ab8',
    'log10|i31085160044973467938156432007945032647477360390847599661218' +
    '708824638703700642931525958992280710528875715481480572048207796584' +
    '817058916966345361905665830715050776049177938339530756161242117290' +
    '246235322662384393521655755621714407949109295872171224808039582280' +
    '846871169820174875302785750075364222078982394218307424081615618737' +
    '329079630277686733043277810282650265888110334492977342625948125301' +
    '715719593703296402434092563839072188534862861898227636329777686091' +
    '271681517011159157623177725266588886081426287561729925808110024984' +
    '487793648732872751064747972362768879578996922446682705486543304841' +
    '452088430947977364526973468518917928495333919042161052245947646221' +
    '677171582490078886774334734993743300468175721881050182054584545450' +
    '50432498643660031823621571578478225081637444580905961|f40881bf0bfa' +
    'f0983',
    'log10|i34401744793736914579310929790628687483321082162824338609394' +
    '037952473496809452601530296453951088885922002759832207714171849131' +
    '645994674763758649556383699876043396444344718918844|f4065f12baace2' +
    '880',
    'log10|i72537433286664956911141125856793220299116824494555049634815' +
    '157375582488214290362570053113771498109781230782609597085489061526' +
    '953349436523538467050394684943329342615057206178222430025559885516' +
    '475958938067791983383390296108536492204181479031477943203756163062' +
    '206351333207899717972082577959628000193130728064800848447167300466' +
    '929548421471021434184767735547232065833669939875751045298309350304' +
    '015241439144037469765813352926505500844679698831229545909786137030' +
    '067718892981906522576108125661946265951993011501542495262223034572' +
    '520853361787139535218285984385380309468967211367341554071356679156' +
    '849107532597037830332405153465466056964658447321182970589328507381' +
    '321608776541410563812444003767138756813162750979765996256870668757' +
    '041491657796293401602358905612700794|f408796e26e6d28ba',
    'log10|i24396925988109440722127030488582083010043174462056684333654' +
    '521292545046903455652180276378218520950254404919281252280941165634' +
    '962441670342237844948001604775744047255412291766261361462578498104' +
    '4527527536042652414321351132089|f406bac650c990e05',
    'log10|i26879037649135365478662895313575476018589462460038642484414' +
    '570819053789457586454577883746488851545712936212705532771346939365' +
    '298992651673793240663528967332|f40634dbdc1d51f1d',
    'log|i0 i0|!ValueError:math domain error',
    'log|i0 i1|!ValueError:math domain error',
    'log|i0 i2|!ValueError:math domain error',
    'log|i0 i1000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '00000000000000000000000000000|!ValueError:math domain error',
    'log|i1 i0|!ValueError:math domain error',
    'log|i1 i1|!ZeroDivisionError:float division by zero',
    'log|i1 i2|f0000000000000000',
    'log|i1 i1000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '00000000000000000000000000000|f0000000000000000',
    'log|i10 i0|!ValueError:math domain error',
    'log|i10 i1|!ZeroDivisionError:float division by zero',
    'log|i10 i2|f400a934f0979a372',
    'log|i10 i100000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000|f3f6767dce434a9b2',
    'log|i1000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '0000000000 i0|!ValueError:math domain error',
    'log|i1000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '0000000000 i1|!ZeroDivisionError:float division by zero',
    'log|i1000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '0000000000 i2|f4094c315bf6707b0',
    'log|i1000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '0000000000 i100000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000000000000000000000000000000000000' +
    '000000000000000000000000000000000|f3ff2492492492492',
    'bigprod|i34 i3493814364643512 i-48816405247741519326645460 i689857' +
    '48130245559431|i-4000404592359463585079712719090343019440184834914' +
    '01478059510080',
    'bigprod3|i34 i3493814364643512 i-48816405247741519326645460 i68985' +
    '748130245559431|i1200121377707839075523913815727102905832055450474' +
    '204434178530240',
    'bigsumprod|i34 i3493814364643512 i-48816405247741519326645460 i689' +
    '85748130245559431/i-9002 i-388153522679829498700644 i0 i-99043|i-1' +
    '356136353225776357873423847529207852329',
    'bigprod|i564907683611300847053897959882 i3311655194 i6180509248877' +
    '097 i5606044313562549 i766809248651443389|i49703929365071483039730' +
    '015304770814065564803307874784702378298657066177055845363217200036',
    'bigprod3|i564907683611300847053897959882 i3311655194 i618050924887' +
    '7097 i5606044313562549 i766809248651443389|i-149111788095214449119' +
    '190045914312442196694409923624354107134895971198531167536089651600' +
    '108',
    'bigsumprod|i564907683611300847053897959882 i3311655194 i6180509248' +
    '877097 i5606044313562549 i766809248651443389/i-9514320701916291791' +
    '9501833 i-15441 i-6483824459 i-971490212714156415823876 i-10462508' +
    '17067926|i-5374712868854578904988160764714027843235514725479109092' +
    '1',
    'bigprod|i-994 i-83463 i-63221328234179959189323195880 i-2208 i-456' +
    '93869|i-529177039769336987103987780523776998688158430720',
    'bigprod3|i-994 i-83463 i-63221328234179959189323195880 i-2208 i-45' +
    '693869|i1587531119308010961311963341571330996064475292160',
    'bigsumprod|i-994 i-83463 i-63221328234179959189323195880 i-2208 i-' +
    '45693869/i387386796319924401364980488 i74276106126516 i37242114478' +
    '262294518063 i963357031143594805747947747 i-6671179182620694664881' +
    '438212|i-2354495943565125935573154012106569041879847253093568',
    'bigprod|i214586 i614191041653975295 i1534681288 i-840133967846885 ' +
    'i643836951265762354746|i-10940760279232318765213350808285496605156' +
    '5962687596502490698517237600',
    'bigprod3|i214586 i614191041653975295 i1534681288 i-840133967846885' +
    ' i643836951265762354746|i32822280837696956295640052424856489815469' +
    '7888062789507472095551712800',
    'bigsumprod|i214586 i614191041653975295 i1534681288 i-8401339678468' +
    '85 i643836951265762354746/i0 i-40462211560904435221213990 i1083991' +
    '44069133205 i-23471762267365172394349919 i-981043713503648298|i-24' +
    '832440073642936876197104763659241866379003',
    'bigprod|i-98899013902631 i-1163|i115019553168759853',
    'bigprod3|i-98899013902631 i-1163|i-345058659506279559',
    'bigsumprod|i-98899013902631 i-1163/i9765625871563789508725088343 i' +
    '-4894463780950114940465|i-9658107688396801893358996362655569993696' +
    '38',
    'bigprod|i46415484797890119354246309621 i529078986510501085797 i908' +
    '632532999728193101498 i-853966 i-411382324385950049 i-766450963951' +
    '821083207374|i-600817077730004159142816539560562644420349281181372' +
    '828108566141726635958168710864109186864482815326691166982964534312' +
    '5416',
    'bigprod3|i46415484797890119354246309621 i529078986510501085797 i90' +
    '8632532999728193101498 i-853966 i-411382324385950049 i-76645096395' +
    '1821083207374|i180245123319001247742844961868168793326104784354411' +
    '848432569842517990787450613259232756059344844598007350094889360293' +
    '76248',
    'bigsumprod|i46415484797890119354246309621 i529078986510501085797 i' +
    '908632532999728193101498 i-853966 i-411382324385950049 i-766450963' +
    '951821083207374/i7435057 i-5099169516929772 i242412861145058103104' +
    '9 i45 i-2108470787771597290558367 i97208675297|i220350950572576135' +
    '8769429807172384400683087950',
    'bigprod||i1',
    'bigprod3||i-3',
    'bigsumprod|/|i0',
    'bigprod|i-9598980081190327517921178 i-33113117362 i-52 i-8|i132226' +
    '496057325531164219124157785653376',
    'bigprod3|i-9598980081190327517921178 i-33113117362 i-52 i-8|i-3966' +
    '79488171976593492657372473356960128',
    'bigsumprod|i-9598980081190327517921178 i-33113117362 i-52 i-8/i197' +
    '92432781694743327407233062 i1882880637625949698 i48126145181913541' +
    '491200306741 i6274369019623804545383098|i-189987168029786307227153' +
    '973689688319013998492553059028',
    'bigprod|i4799867836924412759 i-7576 i761 i73 i-8777916547740463203' +
    '95|i1773242819483842950752705563720914346782288202040',
    'bigprod3|i4799867836924412759 i-7576 i761 i73 i-877791654774046320' +
    '395|i-5319728458451528852258116691162743040346864606120',
    'bigsumprod|i4799867836924412759 i-7576 i761 i73 i-8777916547740463' +
    '20395/i-1606678284 i948512849958389310 i44684951774180178732968435' +
    '533 i-4564754 i-274038288|i34238084971840492837648296259215',
    'bigprod|i73128530985532756516 i-1314544 i0 i684101740295014616523|' +
    'i0',
    'bigprod3|i73128530985532756516 i-1314544 i0 i684101740295014616523' +
    '|i0',
    'bigsumprod|i73128530985532756516 i-1314544 i0 i6841017402950146165' +
    '23/i534721489207970 i24705459 i69271525442670457927 i9410606711632' +
    '27|i682884639858133321354615161027936545',
    'bigprod|i0|i0',
    'bigprod3|i0|i0',
    'bigsumprod|i0/i16529454645293732563|i0',
    'bigprod|i-2570880213951611 i259828920679630358817 i-497|i331990548' +
    '500269137554768819362386480939',
    'bigprod3|i-2570880213951611 i259828920679630358817 i-497|i-9959716' +
    '45500807412664306458087159442817',
    'bigsumprod|i-2570880213951611 i259828920679630358817 i-497/i147953' +
    '39640 i-853572882272405 i2967640320355458|i-2217829207602772286219' +
    '42698974367551',
    'bigprod|i6281284408902 i3485393145209419045209156728 i673543998515' +
    '909720662349 i-9742684503964563|i-14366297007996644486295380022019' +
    '2939545632091769302625691355831805691275584951472',
    'bigprod3|i6281284408902 i3485393145209419045209156728 i67354399851' +
    '5909720662349 i-9742684503964563|i43098891023989933458886140066057' +
    '8818636896275307907877074067495417073826754854416',
    'bigsumprod|i6281284408902 i3485393145209419045209156728 i673543998' +
    '515909720662349 i-9742684503964563/i2055505060470487738 i-96064890' +
    '28455 i-4972183683 i309343886454235500173191335550|i-3013873371348' +
    '198873215777554047791191070017581',
    'bigprod|i-800328840602637 i-7003440 i502919752724284878|i281889288' +
    '2366134782649485247330922103840',
    'bigprod3|i-800328840602637 i-7003440 i502919752724284878|i-8456678' +
    '647098404347948455741992766311520',
    'bigsumprod|i-800328840602637 i-7003440 i502919752724284878/i-97965' +
    '1618 i-33606 i23872528897821307068|i120059663301964208147080156643' +
    '36639010',
    'bigprod||i1',
    'bigprod3||i-3',
    'bigsumprod|/|i0',
    'bigprod|i4927295319822714359841|i4927295319822714359841',
    'bigprod3|i4927295319822714359841|i-14781885959468143079523',
    'bigsumprod|i4927295319822714359841/i47101261492981936291|i23208182' +
    '5312115730235102699458826710889731',
    'bigprod|i98174268 i71252085496482868301183621961|i6995121337090622' +
    '170009105619609899548',
    'bigprod3|i98174268 i71252085496482868301183621961|i-20985364011271' +
    '866510027316858829698644',
    'bigsumprod|i98174268 i71252085496482868301183621961/i9454513421 i3' +
    '21856306257792278323483024|i22932933051062389439141375682112871670' +
    '805827903619940892',
    'bigprod|i6553898458277942 i678281972146462 i572953715117326 i29746' +
    '5341027880108888 i211991915649552760 i-78703927286|i-1264100483011' +
    '956722013002981645405655958414041280775829364582668011721875906421' +
    '5175580219806720',
    'bigprod3|i6553898458277942 i678281972146462 i572953715117326 i2974' +
    '65341027880108888 i211991915649552760 i-78703927286|i3792301449035' +
    '870166039008944936216967875242123842327488093748004035165627719264' +
    '5526740659420160',
    'bigsumprod|i6553898458277942 i678281972146462 i572953715117326 i29' +
    '7465341027880108888 i211991915649552760 i-78703927286/i-470 i19718' +
    '9798681533423971058932 i-4876393 i606348563503 i151604943068159173' +
    '1 i13550506039233061309773|i13375060604098697291506033532627259775' +
    '6872',
    'bigprod|i-1 i-84832757021074247703127347 i5617503989859|i476548351' +
    '036623681818594738324473574073',
    'bigprod3|i-1 i-84832757021074247703127347 i5617503989859|i-1429645' +
    '053109871045455784214973420722219',
    'bigsumprod|i-1 i-84832757021074247703127347 i5617503989859/i-27175' +
    '899 i-76620343 i-4694401217194382|i6499888569772799499093660567223' +
    '782',
    'bigprod|i-1902441674928358 i-396396929705940123191818679387 i71431' +
    '360569443483883965489|i5386796327304598358928087139334191082884722' +
    '0143108346763755957003240994',
    'bigprod3|i-1902441674928358 i-396396929705940123191818679387 i7143' +
    '1360569443483883965489|i-16160388981913795076784261418002573248654' +
    '1660429325040291267871009722982',
    'bigsumprod|i-1902441674928358 i-396396929705940123191818679387 i71' +
    '431360569443483883965489/i528805990 i7509235943685904673352918 i72' +
    '251608764218986|i-297663807250941946954854587946736563961630232901' +
    '1591532',
    'bigprod|i487045479335 i9014160|i4390305878002383600',
    'bigprod3|i487045479335 i9014160|i-13170917634007150800',
    'bigsumprod|i487045479335 i9014160/i-129348331671038024346208665228' +
    ' i-138941440|i-62998520199903276104710600598342177853780',
    'bigprod||i1',
    'bigprod3||i-3',
    'bigsumprod|/|i0',
    'bigprod|i945134352622425375 i508034240781942051419889063 i12674085' +
    '2352689446333762585 i29017548853187081372|i17658909487764817288392' +
    '317820792913648828404951811522256612349343939709879155006445868975' +
    '00',
    'bigprod3|i945134352622425375 i508034240781942051419889063 i1267408' +
    '52352689446333762585 i29017548853187081372|i-529767284632944518651' +
    '769534623787409464852148554345667698370480318191296374650193376069' +
    '2500',
    'bigsumprod|i945134352622425375 i508034240781942051419889063 i12674' +
    '0852352689446333762585 i29017548853187081372/i2485 i-8115073887226' +
    '226946 i-495167844544282648 i721053|i-4185493395861525844830296635' +
    '912301907636835087',
    'bigprod|i357516618930886186404892918|i357516618930886186404892918',
    'bigprod3|i357516618930886186404892918|i-10725498567926585592146787' +
    '54',
    'bigsumprod|i357516618930886186404892918/i-284648878457174|i-101766' +
    '704608477615248960584202316518893732',
    'bigprod|i-24615668382422992654917664 i-525118284115 i-426198599103' +
    '91 i-64230531323718356546369318800 i8715785382 i-2972069801784715|' +
    'i-9166168528448690132665790968562433131993706758217308842114139661' +
    '42054889732015479810601285667283853440000',
    'bigprod3|i-24615668382422992654917664 i-525118284115 i-42619859910' +
    '391 i-64230531323718356546369318800 i8715785382 i-2972069801784715' +
    '|i2749850558534607039799737290568729939598112027465192652634241898' +
    '426164669196046439431803857001851560320000',
    'bigsumprod|i-24615668382422992654917664 i-525118284115 i-426198599' +
    '10391 i-64230531323718356546369318800 i8715785382 i-29720698017847' +
    '15/i3283222941 i-4850894819 i-497497801217264937038002878925 i-867' +
    '37217 i1242281117028654354979493955 i62233042008493|i2120330291142' +
    '1602211662034544491765291540951');
