{ from exifread 3.5.1, written by src/exif_goldens.py }

type
  TTagName = record
    Id: Word;
    Name: string;
  end;
  TMeaning = record
    Id: Word;
    Value: Int64;
    Text: string;
  end;

const
  EXIF_NAMES: array[0..173] of TTagName = (
    (Id: $00FE; Name: 'SubfileType'),
    (Id: $00FF; Name: 'OldSubfileType'),
    (Id: $0100; Name: 'ImageWidth'),
    (Id: $0101; Name: 'ImageLength'),
    (Id: $0102; Name: 'BitsPerSample'),
    (Id: $0103; Name: 'Compression'),
    (Id: $0106; Name: 'PhotometricInterpretation'),
    (Id: $0107; Name: 'Thresholding'),
    (Id: $0108; Name: 'CellWidth'),
    (Id: $0109; Name: 'CellLength'),
    (Id: $010A; Name: 'FillOrder'),
    (Id: $010D; Name: 'DocumentName'),
    (Id: $010E; Name: 'ImageDescription'),
    (Id: $010F; Name: 'Make'),
    (Id: $0110; Name: 'Model'),
    (Id: $0111; Name: 'StripOffsets'),
    (Id: $0112; Name: 'Orientation'),
    (Id: $0115; Name: 'SamplesPerPixel'),
    (Id: $0116; Name: 'RowsPerStrip'),
    (Id: $0117; Name: 'StripByteCounts'),
    (Id: $0118; Name: 'MinSampleValue'),
    (Id: $0119; Name: 'MaxSampleValue'),
    (Id: $011A; Name: 'XResolution'),
    (Id: $011B; Name: 'YResolution'),
    (Id: $011C; Name: 'PlanarConfiguration'),
    (Id: $011D; Name: 'PageName'),
    (Id: $011E; Name: 'XPosition'),
    (Id: $011F; Name: 'YPosition'),
    (Id: $0122; Name: 'GrayResponseUnit'),
    (Id: $0123; Name: 'GrayResponseCurve'),
    (Id: $0124; Name: 'T4Options'),
    (Id: $0125; Name: 'T6Options'),
    (Id: $0128; Name: 'ResolutionUnit'),
    (Id: $0129; Name: 'PageNumber'),
    (Id: $012C; Name: 'ColorResponseUnit'),
    (Id: $012D; Name: 'TransferFunction'),
    (Id: $0131; Name: 'Software'),
    (Id: $0132; Name: 'DateTime'),
    (Id: $013B; Name: 'Artist'),
    (Id: $013C; Name: 'HostComputer'),
    (Id: $013D; Name: 'Predictor'),
    (Id: $013E; Name: 'WhitePoint'),
    (Id: $013F; Name: 'PrimaryChromaticities'),
    (Id: $0140; Name: 'ColorMap'),
    (Id: $0141; Name: 'HalftoneHints'),
    (Id: $0142; Name: 'TileWidth'),
    (Id: $0143; Name: 'TileLength'),
    (Id: $0144; Name: 'TileOffsets'),
    (Id: $0145; Name: 'TileByteCounts'),
    (Id: $0146; Name: 'BadFaxLines'),
    (Id: $0147; Name: 'CleanFaxData'),
    (Id: $0148; Name: 'ConsecutiveBadFaxLines'),
    (Id: $014A; Name: 'SubIFDs'),
    (Id: $014C; Name: 'InkSet'),
    (Id: $014D; Name: 'InkNames'),
    (Id: $014E; Name: 'NumberofInks'),
    (Id: $0150; Name: 'DotRange'),
    (Id: $0151; Name: 'TargetPrinter'),
    (Id: $0152; Name: 'ExtraSamples'),
    (Id: $0153; Name: 'SampleFormat'),
    (Id: $0154; Name: 'SMinSampleValue'),
    (Id: $0155; Name: 'SMaxSampleValue'),
    (Id: $0156; Name: 'TransferRange'),
    (Id: $0157; Name: 'ClipPath'),
    (Id: $015B; Name: 'JPEGTables'),
    (Id: $0200; Name: 'JPEGProc'),
    (Id: $0201; Name: 'JPEGInterchangeFormat'),
    (Id: $0202; Name: 'JPEGInterchangeFormatLength'),
    (Id: $0211; Name: 'YCbCrCoefficients'),
    (Id: $0212; Name: 'YCbCrSubSampling'),
    (Id: $0213; Name: 'YCbCrPositioning'),
    (Id: $0214; Name: 'ReferenceBlackWhite'),
    (Id: $02BC; Name: 'ApplicationNotes'),
    (Id: $4746; Name: 'Rating'),
    (Id: $828D; Name: 'CFARepeatPatternDim'),
    (Id: $828E; Name: 'CFAPattern'),
    (Id: $828F; Name: 'BatteryLevel'),
    (Id: $8298; Name: 'Copyright'),
    (Id: $829A; Name: 'ExposureTime'),
    (Id: $829D; Name: 'FNumber'),
    (Id: $83BB; Name: 'IPTC/NAA'),
    (Id: $8769; Name: 'ExifOffset'),
    (Id: $8773; Name: 'InterColorProfile'),
    (Id: $8822; Name: 'ExposureProgram'),
    (Id: $8824; Name: 'SpectralSensitivity'),
    (Id: $8825; Name: 'GPSInfo'),
    (Id: $8827; Name: 'ISOSpeedRatings'),
    (Id: $8828; Name: 'OECF'),
    (Id: $8829; Name: 'Interlace'),
    (Id: $882A; Name: 'TimeZoneOffset'),
    (Id: $882B; Name: 'SelfTimerMode'),
    (Id: $8830; Name: 'SensitivityType'),
    (Id: $8832; Name: 'RecommendedExposureIndex'),
    (Id: $8833; Name: 'ISOSpeed'),
    (Id: $9000; Name: 'ExifVersion'),
    (Id: $9003; Name: 'DateTimeOriginal'),
    (Id: $9004; Name: 'DateTimeDigitized'),
    (Id: $9010; Name: 'OffsetTime'),
    (Id: $9011; Name: 'OffsetTimeOriginal'),
    (Id: $9012; Name: 'OffsetTimeDigitized'),
    (Id: $9101; Name: 'ComponentsConfiguration'),
    (Id: $9102; Name: 'CompressedBitsPerPixel'),
    (Id: $9201; Name: 'ShutterSpeedValue'),
    (Id: $9202; Name: 'ApertureValue'),
    (Id: $9203; Name: 'BrightnessValue'),
    (Id: $9204; Name: 'ExposureBiasValue'),
    (Id: $9205; Name: 'MaxApertureValue'),
    (Id: $9206; Name: 'SubjectDistance'),
    (Id: $9207; Name: 'MeteringMode'),
    (Id: $9208; Name: 'LightSource'),
    (Id: $9209; Name: 'Flash'),
    (Id: $920A; Name: 'FocalLength'),
    (Id: $920B; Name: 'FlashEnergy'),
    (Id: $920C; Name: 'SpatialFrequencyResponse'),
    (Id: $920D; Name: 'Noise'),
    (Id: $9211; Name: 'ImageNumber'),
    (Id: $9212; Name: 'SecurityClassification'),
    (Id: $9213; Name: 'ImageHistory'),
    (Id: $9214; Name: 'SubjectArea'),
    (Id: $9215; Name: 'ExposureIndex'),
    (Id: $9216; Name: 'TIFF/EPStandardID'),
    (Id: $927C; Name: 'MakerNote'),
    (Id: $9286; Name: 'UserComment'),
    (Id: $9290; Name: 'SubSecTime'),
    (Id: $9291; Name: 'SubSecTimeOriginal'),
    (Id: $9292; Name: 'SubSecTimeDigitized'),
    (Id: $9C9B; Name: 'XPTitle'),
    (Id: $9C9C; Name: 'XPComment'),
    (Id: $9C9D; Name: 'XPAuthor'),
    (Id: $9C9E; Name: 'XPKeywords'),
    (Id: $9C9F; Name: 'XPSubject'),
    (Id: $A000; Name: 'FlashPixVersion'),
    (Id: $A001; Name: 'ColorSpace'),
    (Id: $A002; Name: 'ExifImageWidth'),
    (Id: $A003; Name: 'ExifImageLength'),
    (Id: $A004; Name: 'RelatedSoundFile'),
    (Id: $A005; Name: 'InteroperabilityOffset'),
    (Id: $A20B; Name: 'FlashEnergy'),
    (Id: $A20C; Name: 'SpatialFrequencyResponse'),
    (Id: $A20E; Name: 'FocalPlaneXResolution'),
    (Id: $A20F; Name: 'FocalPlaneYResolution'),
    (Id: $A210; Name: 'FocalPlaneResolutionUnit'),
    (Id: $A214; Name: 'SubjectLocation'),
    (Id: $A215; Name: 'ExposureIndex'),
    (Id: $A217; Name: 'SensingMethod'),
    (Id: $A300; Name: 'FileSource'),
    (Id: $A301; Name: 'SceneType'),
    (Id: $A302; Name: 'CVAPattern'),
    (Id: $A401; Name: 'CustomRendered'),
    (Id: $A402; Name: 'ExposureMode'),
    (Id: $A403; Name: 'WhiteBalance'),
    (Id: $A404; Name: 'DigitalZoomRatio'),
    (Id: $A405; Name: 'FocalLengthIn35mmFilm'),
    (Id: $A406; Name: 'SceneCaptureType'),
    (Id: $A407; Name: 'GainControl'),
    (Id: $A408; Name: 'Contrast'),
    (Id: $A409; Name: 'Saturation'),
    (Id: $A40A; Name: 'Sharpness'),
    (Id: $A40B; Name: 'DeviceSettingDescription'),
    (Id: $A40C; Name: 'SubjectDistanceRange'),
    (Id: $A420; Name: 'ImageUniqueID'),
    (Id: $A430; Name: 'CameraOwnerName'),
    (Id: $A431; Name: 'BodySerialNumber'),
    (Id: $A432; Name: 'LensSpecification'),
    (Id: $A433; Name: 'LensMake'),
    (Id: $A434; Name: 'LensModel'),
    (Id: $A435; Name: 'LensSerialNumber'),
    (Id: $A500; Name: 'Gamma'),
    (Id: $C4A5; Name: 'PrintIM'),
    (Id: $C61A; Name: 'BlackLevel'),
    (Id: $EA1C; Name: 'Padding'),
    (Id: $EA1D; Name: 'OffsetSchema'),
    (Id: $FDE8; Name: 'OwnerName'),
    (Id: $FDE9; Name: 'SerialNumber'));

  GPS_NAMES: array[0..30] of TTagName = (
    (Id: $0000; Name: 'GPSVersionID'),
    (Id: $0001; Name: 'GPSLatitudeRef'),
    (Id: $0002; Name: 'GPSLatitude'),
    (Id: $0003; Name: 'GPSLongitudeRef'),
    (Id: $0004; Name: 'GPSLongitude'),
    (Id: $0005; Name: 'GPSAltitudeRef'),
    (Id: $0006; Name: 'GPSAltitude'),
    (Id: $0007; Name: 'GPSTimeStamp'),
    (Id: $0008; Name: 'GPSSatellites'),
    (Id: $0009; Name: 'GPSStatus'),
    (Id: $000A; Name: 'GPSMeasureMode'),
    (Id: $000B; Name: 'GPSDOP'),
    (Id: $000C; Name: 'GPSSpeedRef'),
    (Id: $000D; Name: 'GPSSpeed'),
    (Id: $000E; Name: 'GPSTrackRef'),
    (Id: $000F; Name: 'GPSTrack'),
    (Id: $0010; Name: 'GPSImgDirectionRef'),
    (Id: $0011; Name: 'GPSImgDirection'),
    (Id: $0012; Name: 'GPSMapDatum'),
    (Id: $0013; Name: 'GPSDestLatitudeRef'),
    (Id: $0014; Name: 'GPSDestLatitude'),
    (Id: $0015; Name: 'GPSDestLongitudeRef'),
    (Id: $0016; Name: 'GPSDestLongitude'),
    (Id: $0017; Name: 'GPSDestBearingRef'),
    (Id: $0018; Name: 'GPSDestBearing'),
    (Id: $0019; Name: 'GPSDestDistanceRef'),
    (Id: $001A; Name: 'GPSDestDistance'),
    (Id: $001B; Name: 'GPSProcessingMethod'),
    (Id: $001C; Name: 'GPSAreaInformation'),
    (Id: $001D; Name: 'GPSDate'),
    (Id: $001E; Name: 'GPSDifferential'));

  INTEROP_NAMES: array[0..4] of TTagName = (
    (Id: $0001; Name: 'InteroperabilityIndex'),
    (Id: $0002; Name: 'InteroperabilityVersion'),
    (Id: $1000; Name: 'RelatedImageFileFormat'),
    (Id: $1001; Name: 'RelatedImageWidth'),
    (Id: $1002; Name: 'RelatedImageLength'));

  MEANINGS: array[0..190] of TMeaning = (
    (Id: $00FE; Value: 0; Text:
      'Full-resolution Image'),
    (Id: $00FE; Value: 1; Text:
      'Reduced-resolution image'),
    (Id: $00FE; Value: 2; Text:
      'Single page of multi-page image'),
    (Id: $00FE; Value: 3; Text:
      'Single page of multi-page reduced-resolution image'),
    (Id: $00FE; Value: 4; Text:
      'Transparency mask'),
    (Id: $00FE; Value: 5; Text:
      'Transparency mask of reduced-resolution image'),
    (Id: $00FE; Value: 6; Text:
      'Transparency mask of multi-page image'),
    (Id: $00FE; Value: 7; Text:
      'Transparency mask of reduced-resolution multi-page image'),
    (Id: $00FE; Value: 65537; Text:
      'Alternate reduced-resolution image'),
    (Id: $00FE; Value: 4294967295; Text:
      'invalid '),
    (Id: $00FF; Value: 1; Text:
      'Full-resolution image'),
    (Id: $00FF; Value: 2; Text:
      'Reduced-resolution image'),
    (Id: $00FF; Value: 3; Text:
      'Single page of multi-page image'),
    (Id: $0103; Value: 1; Text:
      'Uncompressed'),
    (Id: $0103; Value: 2; Text:
      'CCITT 1D'),
    (Id: $0103; Value: 3; Text:
      'T4/Group 3 Fax'),
    (Id: $0103; Value: 4; Text:
      'T6/Group 4 Fax'),
    (Id: $0103; Value: 5; Text:
      'LZW'),
    (Id: $0103; Value: 6; Text:
      'JPEG (old-style)'),
    (Id: $0103; Value: 7; Text:
      'JPEG'),
    (Id: $0103; Value: 8; Text:
      'Adobe Deflate'),
    (Id: $0103; Value: 9; Text:
      'JBIG B&W'),
    (Id: $0103; Value: 10; Text:
      'JBIG Color'),
    (Id: $0103; Value: 32766; Text:
      'Next'),
    (Id: $0103; Value: 32769; Text:
      'Epson ERF Compressed'),
    (Id: $0103; Value: 32771; Text:
      'CCIRLEW'),
    (Id: $0103; Value: 32773; Text:
      'PackBits'),
    (Id: $0103; Value: 32809; Text:
      'Thunderscan'),
    (Id: $0103; Value: 32895; Text:
      'IT8CTPAD'),
    (Id: $0103; Value: 32896; Text:
      'IT8LW'),
    (Id: $0103; Value: 32897; Text:
      'IT8MP'),
    (Id: $0103; Value: 32898; Text:
      'IT8BL'),
    (Id: $0103; Value: 32908; Text:
      'PixarFilm'),
    (Id: $0103; Value: 32909; Text:
      'PixarLog'),
    (Id: $0103; Value: 32946; Text:
      'Deflate'),
    (Id: $0103; Value: 32947; Text:
      'DCS'),
    (Id: $0103; Value: 34661; Text:
      'JBIG'),
    (Id: $0103; Value: 34676; Text:
      'SGILog'),
    (Id: $0103; Value: 34677; Text:
      'SGILog24'),
    (Id: $0103; Value: 34712; Text:
      'JPEG 2000'),
    (Id: $0103; Value: 34713; Text:
      'Nikon NEF Compressed'),
    (Id: $0103; Value: 65000; Text:
      'Kodak DCR Compressed'),
    (Id: $0103; Value: 65535; Text:
      'Pentax PEF Compressed'),
    (Id: $0112; Value: 1; Text:
      'Horizontal (normal)'),
    (Id: $0112; Value: 2; Text:
      'Mirrored horizontal'),
    (Id: $0112; Value: 3; Text:
      'Rotated 180'),
    (Id: $0112; Value: 4; Text:
      'Mirrored vertical'),
    (Id: $0112; Value: 5; Text:
      'Mirrored horizontal then rotated 90 CCW'),
    (Id: $0112; Value: 6; Text:
      'Rotated 90 CW'),
    (Id: $0112; Value: 7; Text:
      'Mirrored horizontal then rotated 90 CW'),
    (Id: $0112; Value: 8; Text:
      'Rotated 90 CCW'),
    (Id: $0122; Value: 1; Text:
      '0.1'),
    (Id: $0122; Value: 2; Text:
      '0.001'),
    (Id: $0122; Value: 3; Text:
      '0.0001'),
    (Id: $0122; Value: 4; Text:
      '1e-05'),
    (Id: $0122; Value: 5; Text:
      '1e-06'),
    (Id: $0128; Value: 1; Text:
      'Not Absolute'),
    (Id: $0128; Value: 2; Text:
      'Pixels/Inch'),
    (Id: $0128; Value: 3; Text:
      'Pixels/Centimeter'),
    (Id: $013D; Value: 1; Text:
      'None'),
    (Id: $013D; Value: 2; Text:
      'Horizontal differencing'),
    (Id: $0147; Value: 0; Text:
      'Clean'),
    (Id: $0147; Value: 1; Text:
      'Regenerated'),
    (Id: $0147; Value: 2; Text:
      'Unclean'),
    (Id: $014C; Value: 1; Text:
      'CMYK'),
    (Id: $014C; Value: 2; Text:
      'Not CMYK'),
    (Id: $0152; Value: 0; Text:
      'Unspecified'),
    (Id: $0152; Value: 1; Text:
      'Associated Alpha'),
    (Id: $0152; Value: 2; Text:
      'Unassociated Alpha'),
    (Id: $0153; Value: 1; Text:
      'Unsigned'),
    (Id: $0153; Value: 2; Text:
      'Signed'),
    (Id: $0153; Value: 3; Text:
      'Float'),
    (Id: $0153; Value: 4; Text:
      'Undefined'),
    (Id: $0153; Value: 5; Text:
      'Complex int'),
    (Id: $0153; Value: 6; Text:
      'Complex float'),
    (Id: $0213; Value: 1; Text:
      'Centered'),
    (Id: $0213; Value: 2; Text:
      'Co-sited'),
    (Id: $8822; Value: 0; Text:
      'Unidentified'),
    (Id: $8822; Value: 1; Text:
      'Manual'),
    (Id: $8822; Value: 2; Text:
      'Program Normal'),
    (Id: $8822; Value: 3; Text:
      'Aperture Priority'),
    (Id: $8822; Value: 4; Text:
      'Shutter Priority'),
    (Id: $8822; Value: 5; Text:
      'Program Creative'),
    (Id: $8822; Value: 6; Text:
      'Program Action'),
    (Id: $8822; Value: 7; Text:
      'Portrait Mode'),
    (Id: $8822; Value: 8; Text:
      'Landscape Mode'),
    (Id: $8830; Value: 0; Text:
      'Unknown'),
    (Id: $8830; Value: 1; Text:
      'Standard Output Sensitivity'),
    (Id: $8830; Value: 2; Text:
      'Recommended Exposure Index'),
    (Id: $8830; Value: 3; Text:
      'ISO Speed'),
    (Id: $8830; Value: 4; Text:
      'Standard Output Sensitivity and Recommended Exposure Index'),
    (Id: $8830; Value: 5; Text:
      'Standard Output Sensitivity and ISO Speed'),
    (Id: $8830; Value: 6; Text:
      'Recommended Exposure Index and ISO Speed'),
    (Id: $8830; Value: 7; Text:
      'Standard Output Sensitivity, Recommended Exposure Index and I' +
    'SO Speed'),
    (Id: $9101; Value: 0; Text:
      ''),
    (Id: $9101; Value: 1; Text:
      'Y'),
    (Id: $9101; Value: 2; Text:
      'Cb'),
    (Id: $9101; Value: 3; Text:
      'Cr'),
    (Id: $9101; Value: 4; Text:
      'Red'),
    (Id: $9101; Value: 5; Text:
      'Green'),
    (Id: $9101; Value: 6; Text:
      'Blue'),
    (Id: $9207; Value: 0; Text:
      'Unidentified'),
    (Id: $9207; Value: 1; Text:
      'Average'),
    (Id: $9207; Value: 2; Text:
      'CenterWeightedAverage'),
    (Id: $9207; Value: 3; Text:
      'Spot'),
    (Id: $9207; Value: 4; Text:
      'MultiSpot'),
    (Id: $9207; Value: 5; Text:
      'Pattern'),
    (Id: $9207; Value: 6; Text:
      'Partial'),
    (Id: $9207; Value: 255; Text:
      'other'),
    (Id: $9208; Value: 0; Text:
      'Unknown'),
    (Id: $9208; Value: 1; Text:
      'Daylight'),
    (Id: $9208; Value: 2; Text:
      'Fluorescent'),
    (Id: $9208; Value: 3; Text:
      'Tungsten (incandescent light)'),
    (Id: $9208; Value: 4; Text:
      'Flash'),
    (Id: $9208; Value: 9; Text:
      'Fine weather'),
    (Id: $9208; Value: 10; Text:
      'Cloudy weather'),
    (Id: $9208; Value: 11; Text:
      'Shade'),
    (Id: $9208; Value: 12; Text:
      'Daylight fluorescent (D 5700 - 7100K)'),
    (Id: $9208; Value: 13; Text:
      'Day white fluorescent (N 4600 - 5400K)'),
    (Id: $9208; Value: 14; Text:
      'Cool white fluorescent (W 3900 - 4500K)'),
    (Id: $9208; Value: 15; Text:
      'White fluorescent (WW 3200 - 3700K)'),
    (Id: $9208; Value: 17; Text:
      'Standard light A'),
    (Id: $9208; Value: 18; Text:
      'Standard light B'),
    (Id: $9208; Value: 19; Text:
      'Standard light C'),
    (Id: $9208; Value: 20; Text:
      'D55'),
    (Id: $9208; Value: 21; Text:
      'D65'),
    (Id: $9208; Value: 22; Text:
      'D75'),
    (Id: $9208; Value: 23; Text:
      'D50'),
    (Id: $9208; Value: 24; Text:
      'ISO studio tungsten'),
    (Id: $9208; Value: 255; Text:
      'other light source'),
    (Id: $9209; Value: 0; Text:
      'Flash did not fire'),
    (Id: $9209; Value: 1; Text:
      'Flash fired'),
    (Id: $9209; Value: 5; Text:
      'Strobe return light not detected'),
    (Id: $9209; Value: 7; Text:
      'Strobe return light detected'),
    (Id: $9209; Value: 9; Text:
      'Flash fired, compulsory flash mode'),
    (Id: $9209; Value: 13; Text:
      'Flash fired, compulsory flash mode, return light not detected'),
    (Id: $9209; Value: 15; Text:
      'Flash fired, compulsory flash mode, return light detected'),
    (Id: $9209; Value: 16; Text:
      'Flash did not fire, compulsory flash mode'),
    (Id: $9209; Value: 24; Text:
      'Flash did not fire, auto mode'),
    (Id: $9209; Value: 25; Text:
      'Flash fired, auto mode'),
    (Id: $9209; Value: 29; Text:
      'Flash fired, auto mode, return light not detected'),
    (Id: $9209; Value: 31; Text:
      'Flash fired, auto mode, return light detected'),
    (Id: $9209; Value: 32; Text:
      'No flash function'),
    (Id: $9209; Value: 65; Text:
      'Flash fired, red-eye reduction mode'),
    (Id: $9209; Value: 69; Text:
      'Flash fired, red-eye reduction mode, return light not detecte' +
    'd'),
    (Id: $9209; Value: 71; Text:
      'Flash fired, red-eye reduction mode, return light detected'),
    (Id: $9209; Value: 73; Text:
      'Flash fired, compulsory flash mode, red-eye reduction mode'),
    (Id: $9209; Value: 77; Text:
      'Flash fired, compulsory flash mode, red-eye reduction mode, r' +
    'eturn light not detected'),
    (Id: $9209; Value: 79; Text:
      'Flash fired, compulsory flash mode, red-eye reduction mode, r' +
    'eturn light detected'),
    (Id: $9209; Value: 89; Text:
      'Flash fired, auto mode, red-eye reduction mode'),
    (Id: $9209; Value: 93; Text:
      'Flash fired, auto mode, return light not detected, red-eye re' +
    'duction mode'),
    (Id: $9209; Value: 95; Text:
      'Flash fired, auto mode, return light detected, red-eye reduct' +
    'ion mode'),
    (Id: $A001; Value: 1; Text:
      'sRGB'),
    (Id: $A001; Value: 2; Text:
      'Adobe RGB'),
    (Id: $A001; Value: 65535; Text:
      'Uncalibrated'),
    (Id: $A217; Value: 1; Text:
      'Not defined'),
    (Id: $A217; Value: 2; Text:
      'One-chip color area'),
    (Id: $A217; Value: 3; Text:
      'Two-chip color area'),
    (Id: $A217; Value: 4; Text:
      'Three-chip color area'),
    (Id: $A217; Value: 5; Text:
      'Color sequential area'),
    (Id: $A217; Value: 7; Text:
      'Trilinear'),
    (Id: $A217; Value: 8; Text:
      'Color sequential linear'),
    (Id: $A300; Value: 1; Text:
      'Film Scanner'),
    (Id: $A300; Value: 2; Text:
      'Reflection Print Scanner'),
    (Id: $A300; Value: 3; Text:
      'Digital Camera'),
    (Id: $A301; Value: 1; Text:
      'Directly Photographed'),
    (Id: $A401; Value: 0; Text:
      'Normal'),
    (Id: $A401; Value: 1; Text:
      'Custom'),
    (Id: $A402; Value: 0; Text:
      'Auto Exposure'),
    (Id: $A402; Value: 1; Text:
      'Manual Exposure'),
    (Id: $A402; Value: 2; Text:
      'Auto Bracket'),
    (Id: $A403; Value: 0; Text:
      'Auto'),
    (Id: $A403; Value: 1; Text:
      'Manual'),
    (Id: $A406; Value: 0; Text:
      'Standard'),
    (Id: $A406; Value: 1; Text:
      'Landscape'),
    (Id: $A406; Value: 2; Text:
      'Portrait'),
    (Id: $A406; Value: 3; Text:
      'Night'),
    (Id: $A407; Value: 0; Text:
      'None'),
    (Id: $A407; Value: 1; Text:
      'Low gain up'),
    (Id: $A407; Value: 2; Text:
      'High gain up'),
    (Id: $A407; Value: 3; Text:
      'Low gain down'),
    (Id: $A407; Value: 4; Text:
      'High gain down'),
    (Id: $A408; Value: 0; Text:
      'Normal'),
    (Id: $A408; Value: 1; Text:
      'Soft'),
    (Id: $A408; Value: 2; Text:
      'Hard'),
    (Id: $A409; Value: 0; Text:
      'Normal'),
    (Id: $A409; Value: 1; Text:
      'Soft'),
    (Id: $A409; Value: 2; Text:
      'Hard'),
    (Id: $A40A; Value: 0; Text:
      'Normal'),
    (Id: $A40A; Value: 1; Text:
      'Soft'),
    (Id: $A40A; Value: 2; Text:
      'Hard'));
