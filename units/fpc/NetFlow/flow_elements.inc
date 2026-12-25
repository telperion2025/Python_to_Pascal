{ Written by src/netflow_goldens.py from the registry of IANA, "IPFIX
  Information Elements"; do not edit. }
const
  ELEMENTS: array[0..459] of record
    Id: Word;
    Name: string;
    Kind: TFlowKind;
  end = (
    (Id: 1; Name: 'octetDeltaCount';
      Kind: fkUnsigned),
    (Id: 2; Name: 'packetDeltaCount';
      Kind: fkUnsigned),
    (Id: 3; Name: 'deltaFlowCount';
      Kind: fkUnsigned),
    (Id: 4; Name: 'protocolIdentifier';
      Kind: fkUnsigned),
    (Id: 5; Name: 'ipClassOfService';
      Kind: fkUnsigned),
    (Id: 6; Name: 'tcpControlBits';
      Kind: fkUnsigned),
    (Id: 7; Name: 'sourceTransportPort';
      Kind: fkUnsigned),
    (Id: 8; Name: 'sourceIPv4Address';
      Kind: fkIp),
    (Id: 9; Name: 'sourceIPv4PrefixLength';
      Kind: fkUnsigned),
    (Id: 10; Name: 'ingressInterface';
      Kind: fkUnsigned),
    (Id: 11; Name: 'destinationTransportPort';
      Kind: fkUnsigned),
    (Id: 12; Name: 'destinationIPv4Address';
      Kind: fkIp),
    (Id: 13; Name: 'destinationIPv4PrefixLength';
      Kind: fkUnsigned),
    (Id: 14; Name: 'egressInterface';
      Kind: fkUnsigned),
    (Id: 15; Name: 'ipNextHopIPv4Address';
      Kind: fkIp),
    (Id: 16; Name: 'bgpSourceAsNumber';
      Kind: fkUnsigned),
    (Id: 17; Name: 'bgpDestinationAsNumber';
      Kind: fkUnsigned),
    (Id: 18; Name: 'bgpNextHopIPv4Address';
      Kind: fkIp),
    (Id: 19; Name: 'postMCastPacketDeltaCount';
      Kind: fkUnsigned),
    (Id: 20; Name: 'postMCastOctetDeltaCount';
      Kind: fkUnsigned),
    (Id: 21; Name: 'flowEndSysUpTime';
      Kind: fkUnsigned),
    (Id: 22; Name: 'flowStartSysUpTime';
      Kind: fkUnsigned),
    (Id: 23; Name: 'postOctetDeltaCount';
      Kind: fkUnsigned),
    (Id: 24; Name: 'postPacketDeltaCount';
      Kind: fkUnsigned),
    (Id: 25; Name: 'minimumIpTotalLength';
      Kind: fkUnsigned),
    (Id: 26; Name: 'maximumIpTotalLength';
      Kind: fkUnsigned),
    (Id: 27; Name: 'sourceIPv6Address';
      Kind: fkIp),
    (Id: 28; Name: 'destinationIPv6Address';
      Kind: fkIp),
    (Id: 29; Name: 'sourceIPv6PrefixLength';
      Kind: fkUnsigned),
    (Id: 30; Name: 'destinationIPv6PrefixLength';
      Kind: fkUnsigned),
    (Id: 31; Name: 'flowLabelIPv6';
      Kind: fkUnsigned),
    (Id: 32; Name: 'icmpTypeCodeIPv4';
      Kind: fkUnsigned),
    (Id: 33; Name: 'igmpType';
      Kind: fkUnsigned),
    (Id: 34; Name: 'samplingInterval';
      Kind: fkUnsigned),
    (Id: 35; Name: 'samplingAlgorithm';
      Kind: fkUnsigned),
    (Id: 36; Name: 'flowActiveTimeout';
      Kind: fkUnsigned),
    (Id: 37; Name: 'flowIdleTimeout';
      Kind: fkUnsigned),
    (Id: 38; Name: 'engineType';
      Kind: fkUnsigned),
    (Id: 39; Name: 'engineId';
      Kind: fkUnsigned),
    (Id: 40; Name: 'exportedOctetTotalCount';
      Kind: fkUnsigned),
    (Id: 41; Name: 'exportedMessageTotalCount';
      Kind: fkUnsigned),
    (Id: 42; Name: 'exportedFlowRecordTotalCount';
      Kind: fkUnsigned),
    (Id: 43; Name: 'ipv4RouterSc';
      Kind: fkIp),
    (Id: 44; Name: 'sourceIPv4Prefix';
      Kind: fkIp),
    (Id: 45; Name: 'destinationIPv4Prefix';
      Kind: fkIp),
    (Id: 46; Name: 'mplsTopLabelType';
      Kind: fkUnsigned),
    (Id: 47; Name: 'mplsTopLabelIPv4Address';
      Kind: fkIp),
    (Id: 48; Name: 'samplerId';
      Kind: fkUnsigned),
    (Id: 49; Name: 'samplerMode';
      Kind: fkUnsigned),
    (Id: 50; Name: 'samplerRandomInterval';
      Kind: fkUnsigned),
    (Id: 51; Name: 'classId';
      Kind: fkUnsigned),
    (Id: 52; Name: 'minimumTTL';
      Kind: fkUnsigned),
    (Id: 53; Name: 'maximumTTL';
      Kind: fkUnsigned),
    (Id: 54; Name: 'fragmentIdentification';
      Kind: fkUnsigned),
    (Id: 55; Name: 'postIpClassOfService';
      Kind: fkUnsigned),
    (Id: 56; Name: 'sourceMacAddress';
      Kind: fkMac),
    (Id: 57; Name: 'postDestinationMacAddress';
      Kind: fkMac),
    (Id: 58; Name: 'vlanId';
      Kind: fkUnsigned),
    (Id: 59; Name: 'postVlanId';
      Kind: fkUnsigned),
    (Id: 60; Name: 'ipVersion';
      Kind: fkUnsigned),
    (Id: 61; Name: 'flowDirection';
      Kind: fkUnsigned),
    (Id: 62; Name: 'ipNextHopIPv6Address';
      Kind: fkIp),
    (Id: 63; Name: 'bgpNextHopIPv6Address';
      Kind: fkIp),
    (Id: 64; Name: 'ipv6ExtensionHeaders';
      Kind: fkUnsigned),
    (Id: 70; Name: 'mplsTopLabelStackSection';
      Kind: fkBytes),
    (Id: 71; Name: 'mplsLabelStackSection2';
      Kind: fkBytes),
    (Id: 72; Name: 'mplsLabelStackSection3';
      Kind: fkBytes),
    (Id: 73; Name: 'mplsLabelStackSection4';
      Kind: fkBytes),
    (Id: 74; Name: 'mplsLabelStackSection5';
      Kind: fkBytes),
    (Id: 75; Name: 'mplsLabelStackSection6';
      Kind: fkBytes),
    (Id: 76; Name: 'mplsLabelStackSection7';
      Kind: fkBytes),
    (Id: 77; Name: 'mplsLabelStackSection8';
      Kind: fkBytes),
    (Id: 78; Name: 'mplsLabelStackSection9';
      Kind: fkBytes),
    (Id: 79; Name: 'mplsLabelStackSection10';
      Kind: fkBytes),
    (Id: 80; Name: 'destinationMacAddress';
      Kind: fkMac),
    (Id: 81; Name: 'postSourceMacAddress';
      Kind: fkMac),
    (Id: 82; Name: 'interfaceName';
      Kind: fkString),
    (Id: 83; Name: 'interfaceDescription';
      Kind: fkString),
    (Id: 84; Name: 'samplerName';
      Kind: fkString),
    (Id: 85; Name: 'octetTotalCount';
      Kind: fkUnsigned),
    (Id: 86; Name: 'packetTotalCount';
      Kind: fkUnsigned),
    (Id: 87; Name: 'flagsAndSamplerId';
      Kind: fkUnsigned),
    (Id: 88; Name: 'fragmentOffset';
      Kind: fkUnsigned),
    (Id: 89; Name: 'forwardingStatus';
      Kind: fkUnsigned),
    (Id: 90; Name: 'mplsVpnRouteDistinguisher';
      Kind: fkBytes),
    (Id: 91; Name: 'mplsTopLabelPrefixLength';
      Kind: fkUnsigned),
    (Id: 92; Name: 'srcTrafficIndex';
      Kind: fkUnsigned),
    (Id: 93; Name: 'dstTrafficIndex';
      Kind: fkUnsigned),
    (Id: 94; Name: 'applicationDescription';
      Kind: fkString),
    (Id: 95; Name: 'applicationId';
      Kind: fkBytes),
    (Id: 96; Name: 'applicationName';
      Kind: fkString),
    (Id: 98; Name: 'postIpDiffServCodePoint';
      Kind: fkUnsigned),
    (Id: 99; Name: 'multicastReplicationFactor';
      Kind: fkUnsigned),
    (Id: 100; Name: 'className';
      Kind: fkString),
    (Id: 101; Name: 'classificationEngineId';
      Kind: fkUnsigned),
    (Id: 102; Name: 'layer2packetSectionOffset';
      Kind: fkUnsigned),
    (Id: 103; Name: 'layer2packetSectionSize';
      Kind: fkUnsigned),
    (Id: 104; Name: 'layer2packetSectionData';
      Kind: fkBytes),
    (Id: 128; Name: 'bgpNextAdjacentAsNumber';
      Kind: fkUnsigned),
    (Id: 129; Name: 'bgpPrevAdjacentAsNumber';
      Kind: fkUnsigned),
    (Id: 130; Name: 'exporterIPv4Address';
      Kind: fkIp),
    (Id: 131; Name: 'exporterIPv6Address';
      Kind: fkIp),
    (Id: 132; Name: 'droppedOctetDeltaCount';
      Kind: fkUnsigned),
    (Id: 133; Name: 'droppedPacketDeltaCount';
      Kind: fkUnsigned),
    (Id: 134; Name: 'droppedOctetTotalCount';
      Kind: fkUnsigned),
    (Id: 135; Name: 'droppedPacketTotalCount';
      Kind: fkUnsigned),
    (Id: 136; Name: 'flowEndReason';
      Kind: fkUnsigned),
    (Id: 137; Name: 'commonPropertiesId';
      Kind: fkUnsigned),
    (Id: 138; Name: 'observationPointId';
      Kind: fkUnsigned),
    (Id: 139; Name: 'icmpTypeCodeIPv6';
      Kind: fkUnsigned),
    (Id: 140; Name: 'mplsTopLabelIPv6Address';
      Kind: fkIp),
    (Id: 141; Name: 'lineCardId';
      Kind: fkUnsigned),
    (Id: 142; Name: 'portId';
      Kind: fkUnsigned),
    (Id: 143; Name: 'meteringProcessId';
      Kind: fkUnsigned),
    (Id: 144; Name: 'exportingProcessId';
      Kind: fkUnsigned),
    (Id: 145; Name: 'templateId';
      Kind: fkUnsigned),
    (Id: 146; Name: 'wlanChannelId';
      Kind: fkUnsigned),
    (Id: 147; Name: 'wlanSSID';
      Kind: fkString),
    (Id: 148; Name: 'flowId';
      Kind: fkUnsigned),
    (Id: 149; Name: 'observationDomainId';
      Kind: fkUnsigned),
    (Id: 150; Name: 'flowStartSeconds';
      Kind: fkSeconds),
    (Id: 151; Name: 'flowEndSeconds';
      Kind: fkSeconds),
    (Id: 152; Name: 'flowStartMilliseconds';
      Kind: fkMilliseconds),
    (Id: 153; Name: 'flowEndMilliseconds';
      Kind: fkMilliseconds),
    (Id: 154; Name: 'flowStartMicroseconds';
      Kind: fkNtp),
    (Id: 155; Name: 'flowEndMicroseconds';
      Kind: fkNtp),
    (Id: 156; Name: 'flowStartNanoseconds';
      Kind: fkNtp),
    (Id: 157; Name: 'flowEndNanoseconds';
      Kind: fkNtp),
    (Id: 158; Name: 'flowStartDeltaMicroseconds';
      Kind: fkUnsigned),
    (Id: 159; Name: 'flowEndDeltaMicroseconds';
      Kind: fkUnsigned),
    (Id: 160; Name: 'systemInitTimeMilliseconds';
      Kind: fkMilliseconds),
    (Id: 161; Name: 'flowDurationMilliseconds';
      Kind: fkUnsigned),
    (Id: 162; Name: 'flowDurationMicroseconds';
      Kind: fkUnsigned),
    (Id: 163; Name: 'observedFlowTotalCount';
      Kind: fkUnsigned),
    (Id: 164; Name: 'ignoredPacketTotalCount';
      Kind: fkUnsigned),
    (Id: 165; Name: 'ignoredOctetTotalCount';
      Kind: fkUnsigned),
    (Id: 166; Name: 'notSentFlowTotalCount';
      Kind: fkUnsigned),
    (Id: 167; Name: 'notSentPacketTotalCount';
      Kind: fkUnsigned),
    (Id: 168; Name: 'notSentOctetTotalCount';
      Kind: fkUnsigned),
    (Id: 169; Name: 'destinationIPv6Prefix';
      Kind: fkIp),
    (Id: 170; Name: 'sourceIPv6Prefix';
      Kind: fkIp),
    (Id: 171; Name: 'postOctetTotalCount';
      Kind: fkUnsigned),
    (Id: 172; Name: 'postPacketTotalCount';
      Kind: fkUnsigned),
    (Id: 173; Name: 'flowKeyIndicator';
      Kind: fkUnsigned),
    (Id: 174; Name: 'postMCastPacketTotalCount';
      Kind: fkUnsigned),
    (Id: 175; Name: 'postMCastOctetTotalCount';
      Kind: fkUnsigned),
    (Id: 176; Name: 'icmpTypeIPv4';
      Kind: fkUnsigned),
    (Id: 177; Name: 'icmpCodeIPv4';
      Kind: fkUnsigned),
    (Id: 178; Name: 'icmpTypeIPv6';
      Kind: fkUnsigned),
    (Id: 179; Name: 'icmpCodeIPv6';
      Kind: fkUnsigned),
    (Id: 180; Name: 'udpSourcePort';
      Kind: fkUnsigned),
    (Id: 181; Name: 'udpDestinationPort';
      Kind: fkUnsigned),
    (Id: 182; Name: 'tcpSourcePort';
      Kind: fkUnsigned),
    (Id: 183; Name: 'tcpDestinationPort';
      Kind: fkUnsigned),
    (Id: 184; Name: 'tcpSequenceNumber';
      Kind: fkUnsigned),
    (Id: 185; Name: 'tcpAcknowledgementNumber';
      Kind: fkUnsigned),
    (Id: 186; Name: 'tcpWindowSize';
      Kind: fkUnsigned),
    (Id: 187; Name: 'tcpUrgentPointer';
      Kind: fkUnsigned),
    (Id: 188; Name: 'tcpHeaderLength';
      Kind: fkUnsigned),
    (Id: 189; Name: 'ipHeaderLength';
      Kind: fkUnsigned),
    (Id: 190; Name: 'totalLengthIPv4';
      Kind: fkUnsigned),
    (Id: 191; Name: 'payloadLengthIPv6';
      Kind: fkUnsigned),
    (Id: 192; Name: 'ipTTL';
      Kind: fkUnsigned),
    (Id: 193; Name: 'nextHeaderIPv6';
      Kind: fkUnsigned),
    (Id: 194; Name: 'mplsPayloadLength';
      Kind: fkUnsigned),
    (Id: 195; Name: 'ipDiffServCodePoint';
      Kind: fkUnsigned),
    (Id: 196; Name: 'ipPrecedence';
      Kind: fkUnsigned),
    (Id: 197; Name: 'fragmentFlags';
      Kind: fkUnsigned),
    (Id: 198; Name: 'octetDeltaSumOfSquares';
      Kind: fkUnsigned),
    (Id: 199; Name: 'octetTotalSumOfSquares';
      Kind: fkUnsigned),
    (Id: 200; Name: 'mplsTopLabelTTL';
      Kind: fkUnsigned),
    (Id: 201; Name: 'mplsLabelStackLength';
      Kind: fkUnsigned),
    (Id: 202; Name: 'mplsLabelStackDepth';
      Kind: fkUnsigned),
    (Id: 203; Name: 'mplsTopLabelExp';
      Kind: fkUnsigned),
    (Id: 204; Name: 'ipPayloadLength';
      Kind: fkUnsigned),
    (Id: 205; Name: 'udpMessageLength';
      Kind: fkUnsigned),
    (Id: 206; Name: 'isMulticast';
      Kind: fkUnsigned),
    (Id: 207; Name: 'ipv4IHL';
      Kind: fkUnsigned),
    (Id: 208; Name: 'ipv4Options';
      Kind: fkUnsigned),
    (Id: 209; Name: 'tcpOptions';
      Kind: fkUnsigned),
    (Id: 210; Name: 'paddingOctets';
      Kind: fkBytes),
    (Id: 211; Name: 'collectorIPv4Address';
      Kind: fkIp),
    (Id: 212; Name: 'collectorIPv6Address';
      Kind: fkIp),
    (Id: 213; Name: 'exportInterface';
      Kind: fkUnsigned),
    (Id: 214; Name: 'exportProtocolVersion';
      Kind: fkUnsigned),
    (Id: 215; Name: 'exportTransportProtocol';
      Kind: fkUnsigned),
    (Id: 216; Name: 'collectorTransportPort';
      Kind: fkUnsigned),
    (Id: 217; Name: 'exporterTransportPort';
      Kind: fkUnsigned),
    (Id: 218; Name: 'tcpSynTotalCount';
      Kind: fkUnsigned),
    (Id: 219; Name: 'tcpFinTotalCount';
      Kind: fkUnsigned),
    (Id: 220; Name: 'tcpRstTotalCount';
      Kind: fkUnsigned),
    (Id: 221; Name: 'tcpPshTotalCount';
      Kind: fkUnsigned),
    (Id: 222; Name: 'tcpAckTotalCount';
      Kind: fkUnsigned),
    (Id: 223; Name: 'tcpUrgTotalCount';
      Kind: fkUnsigned),
    (Id: 224; Name: 'ipTotalLength';
      Kind: fkUnsigned),
    (Id: 225; Name: 'postNATSourceIPv4Address';
      Kind: fkIp),
    (Id: 226; Name: 'postNATDestinationIPv4Address';
      Kind: fkIp),
    (Id: 227; Name: 'postNAPTSourceTransportPort';
      Kind: fkUnsigned),
    (Id: 228; Name: 'postNAPTDestinationTransportPort';
      Kind: fkUnsigned),
    (Id: 229; Name: 'natOriginatingAddressRealm';
      Kind: fkUnsigned),
    (Id: 230; Name: 'natEvent';
      Kind: fkUnsigned),
    (Id: 231; Name: 'initiatorOctets';
      Kind: fkUnsigned),
    (Id: 232; Name: 'responderOctets';
      Kind: fkUnsigned),
    (Id: 233; Name: 'firewallEvent';
      Kind: fkUnsigned),
    (Id: 234; Name: 'ingressVRFID';
      Kind: fkUnsigned),
    (Id: 235; Name: 'egressVRFID';
      Kind: fkUnsigned),
    (Id: 236; Name: 'VRFname';
      Kind: fkString),
    (Id: 237; Name: 'postMplsTopLabelExp';
      Kind: fkUnsigned),
    (Id: 238; Name: 'tcpWindowScale';
      Kind: fkUnsigned),
    (Id: 239; Name: 'biflowDirection';
      Kind: fkUnsigned),
    (Id: 240; Name: 'ethernetHeaderLength';
      Kind: fkUnsigned),
    (Id: 241; Name: 'ethernetPayloadLength';
      Kind: fkUnsigned),
    (Id: 242; Name: 'ethernetTotalLength';
      Kind: fkUnsigned),
    (Id: 243; Name: 'dot1qVlanId';
      Kind: fkUnsigned),
    (Id: 244; Name: 'dot1qPriority';
      Kind: fkUnsigned),
    (Id: 245; Name: 'dot1qCustomerVlanId';
      Kind: fkUnsigned),
    (Id: 246; Name: 'dot1qCustomerPriority';
      Kind: fkUnsigned),
    (Id: 247; Name: 'metroEvcId';
      Kind: fkString),
    (Id: 248; Name: 'metroEvcType';
      Kind: fkUnsigned),
    (Id: 249; Name: 'pseudoWireId';
      Kind: fkUnsigned),
    (Id: 250; Name: 'pseudoWireType';
      Kind: fkUnsigned),
    (Id: 251; Name: 'pseudoWireControlWord';
      Kind: fkUnsigned),
    (Id: 252; Name: 'ingressPhysicalInterface';
      Kind: fkUnsigned),
    (Id: 253; Name: 'egressPhysicalInterface';
      Kind: fkUnsigned),
    (Id: 254; Name: 'postDot1qVlanId';
      Kind: fkUnsigned),
    (Id: 255; Name: 'postDot1qCustomerVlanId';
      Kind: fkUnsigned),
    (Id: 256; Name: 'ethernetType';
      Kind: fkUnsigned),
    (Id: 257; Name: 'postIpPrecedence';
      Kind: fkUnsigned),
    (Id: 258; Name: 'collectionTimeMilliseconds';
      Kind: fkMilliseconds),
    (Id: 259; Name: 'exportSctpStreamId';
      Kind: fkUnsigned),
    (Id: 260; Name: 'maxExportSeconds';
      Kind: fkSeconds),
    (Id: 261; Name: 'maxFlowEndSeconds';
      Kind: fkSeconds),
    (Id: 262; Name: 'messageMD5Checksum';
      Kind: fkBytes),
    (Id: 263; Name: 'messageScope';
      Kind: fkUnsigned),
    (Id: 264; Name: 'minExportSeconds';
      Kind: fkSeconds),
    (Id: 265; Name: 'minFlowStartSeconds';
      Kind: fkSeconds),
    (Id: 266; Name: 'opaqueOctets';
      Kind: fkBytes),
    (Id: 267; Name: 'sessionScope';
      Kind: fkUnsigned),
    (Id: 268; Name: 'maxFlowEndMicroseconds';
      Kind: fkNtp),
    (Id: 269; Name: 'maxFlowEndMilliseconds';
      Kind: fkMilliseconds),
    (Id: 270; Name: 'maxFlowEndNanoseconds';
      Kind: fkNtp),
    (Id: 271; Name: 'minFlowStartMicroseconds';
      Kind: fkNtp),
    (Id: 272; Name: 'minFlowStartMilliseconds';
      Kind: fkMilliseconds),
    (Id: 273; Name: 'minFlowStartNanoseconds';
      Kind: fkNtp),
    (Id: 274; Name: 'collectorCertificate';
      Kind: fkBytes),
    (Id: 275; Name: 'exporterCertificate';
      Kind: fkBytes),
    (Id: 276; Name: 'dataRecordsReliability';
      Kind: fkBoolean),
    (Id: 277; Name: 'observationPointType';
      Kind: fkUnsigned),
    (Id: 278; Name: 'newConnectionDeltaCount';
      Kind: fkUnsigned),
    (Id: 279; Name: 'connectionSumDurationSeconds';
      Kind: fkUnsigned),
    (Id: 280; Name: 'connectionTransactionId';
      Kind: fkUnsigned),
    (Id: 281; Name: 'postNATSourceIPv6Address';
      Kind: fkIp),
    (Id: 282; Name: 'postNATDestinationIPv6Address';
      Kind: fkIp),
    (Id: 283; Name: 'natPoolId';
      Kind: fkUnsigned),
    (Id: 284; Name: 'natPoolName';
      Kind: fkString),
    (Id: 285; Name: 'anonymizationFlags';
      Kind: fkUnsigned),
    (Id: 286; Name: 'anonymizationTechnique';
      Kind: fkUnsigned),
    (Id: 287; Name: 'informationElementIndex';
      Kind: fkUnsigned),
    (Id: 288; Name: 'p2pTechnology';
      Kind: fkString),
    (Id: 289; Name: 'tunnelTechnology';
      Kind: fkString),
    (Id: 290; Name: 'encryptedTechnology';
      Kind: fkString),
    (Id: 291; Name: 'basicList';
      Kind: fkBytes),
    (Id: 292; Name: 'subTemplateList';
      Kind: fkBytes),
    (Id: 293; Name: 'subTemplateMultiList';
      Kind: fkBytes),
    (Id: 294; Name: 'bgpValidityState';
      Kind: fkUnsigned),
    (Id: 295; Name: 'IPSecSPI';
      Kind: fkUnsigned),
    (Id: 296; Name: 'greKey';
      Kind: fkUnsigned),
    (Id: 297; Name: 'natType';
      Kind: fkUnsigned),
    (Id: 298; Name: 'initiatorPackets';
      Kind: fkUnsigned),
    (Id: 299; Name: 'responderPackets';
      Kind: fkUnsigned),
    (Id: 300; Name: 'observationDomainName';
      Kind: fkString),
    (Id: 301; Name: 'selectionSequenceId';
      Kind: fkUnsigned),
    (Id: 302; Name: 'selectorId';
      Kind: fkUnsigned),
    (Id: 303; Name: 'informationElementId';
      Kind: fkUnsigned),
    (Id: 304; Name: 'selectorAlgorithm';
      Kind: fkUnsigned),
    (Id: 305; Name: 'samplingPacketInterval';
      Kind: fkUnsigned),
    (Id: 306; Name: 'samplingPacketSpace';
      Kind: fkUnsigned),
    (Id: 307; Name: 'samplingTimeInterval';
      Kind: fkUnsigned),
    (Id: 308; Name: 'samplingTimeSpace';
      Kind: fkUnsigned),
    (Id: 309; Name: 'samplingSize';
      Kind: fkUnsigned),
    (Id: 310; Name: 'samplingPopulation';
      Kind: fkUnsigned),
    (Id: 311; Name: 'samplingProbability';
      Kind: fkFloat),
    (Id: 312; Name: 'dataLinkFrameSize';
      Kind: fkUnsigned),
    (Id: 313; Name: 'ipHeaderPacketSection';
      Kind: fkBytes),
    (Id: 314; Name: 'ipPayloadPacketSection';
      Kind: fkBytes),
    (Id: 315; Name: 'dataLinkFrameSection';
      Kind: fkBytes),
    (Id: 316; Name: 'mplsLabelStackSection';
      Kind: fkBytes),
    (Id: 317; Name: 'mplsPayloadPacketSection';
      Kind: fkBytes),
    (Id: 318; Name: 'selectorIdTotalPktsObserved';
      Kind: fkUnsigned),
    (Id: 319; Name: 'selectorIdTotalPktsSelected';
      Kind: fkUnsigned),
    (Id: 320; Name: 'absoluteError';
      Kind: fkFloat),
    (Id: 321; Name: 'relativeError';
      Kind: fkFloat),
    (Id: 322; Name: 'observationTimeSeconds';
      Kind: fkSeconds),
    (Id: 323; Name: 'observationTimeMilliseconds';
      Kind: fkMilliseconds),
    (Id: 324; Name: 'observationTimeMicroseconds';
      Kind: fkNtp),
    (Id: 325; Name: 'observationTimeNanoseconds';
      Kind: fkNtp),
    (Id: 326; Name: 'digestHashValue';
      Kind: fkUnsigned),
    (Id: 327; Name: 'hashIPPayloadOffset';
      Kind: fkUnsigned),
    (Id: 328; Name: 'hashIPPayloadSize';
      Kind: fkUnsigned),
    (Id: 329; Name: 'hashOutputRangeMin';
      Kind: fkUnsigned),
    (Id: 330; Name: 'hashOutputRangeMax';
      Kind: fkUnsigned),
    (Id: 331; Name: 'hashSelectedRangeMin';
      Kind: fkUnsigned),
    (Id: 332; Name: 'hashSelectedRangeMax';
      Kind: fkUnsigned),
    (Id: 333; Name: 'hashDigestOutput';
      Kind: fkBoolean),
    (Id: 334; Name: 'hashInitialiserValue';
      Kind: fkUnsigned),
    (Id: 335; Name: 'selectorName';
      Kind: fkString),
    (Id: 336; Name: 'upperCILimit';
      Kind: fkFloat),
    (Id: 337; Name: 'lowerCILimit';
      Kind: fkFloat),
    (Id: 338; Name: 'confidenceLevel';
      Kind: fkFloat),
    (Id: 339; Name: 'informationElementDataType';
      Kind: fkUnsigned),
    (Id: 340; Name: 'informationElementDescription';
      Kind: fkString),
    (Id: 341; Name: 'informationElementName';
      Kind: fkString),
    (Id: 342; Name: 'informationElementRangeBegin';
      Kind: fkUnsigned),
    (Id: 343; Name: 'informationElementRangeEnd';
      Kind: fkUnsigned),
    (Id: 344; Name: 'informationElementSemantics';
      Kind: fkUnsigned),
    (Id: 345; Name: 'informationElementUnits';
      Kind: fkUnsigned),
    (Id: 346; Name: 'privateEnterpriseNumber';
      Kind: fkUnsigned),
    (Id: 347; Name: 'virtualStationInterfaceId';
      Kind: fkBytes),
    (Id: 348; Name: 'virtualStationInterfaceName';
      Kind: fkString),
    (Id: 349; Name: 'virtualStationUUID';
      Kind: fkBytes),
    (Id: 350; Name: 'virtualStationName';
      Kind: fkString),
    (Id: 351; Name: 'layer2SegmentId';
      Kind: fkUnsigned),
    (Id: 352; Name: 'layer2OctetDeltaCount';
      Kind: fkUnsigned),
    (Id: 353; Name: 'layer2OctetTotalCount';
      Kind: fkUnsigned),
    (Id: 354; Name: 'ingressUnicastPacketTotalCount';
      Kind: fkUnsigned),
    (Id: 355; Name: 'ingressMulticastPacketTotalCount';
      Kind: fkUnsigned),
    (Id: 356; Name: 'ingressBroadcastPacketTotalCount';
      Kind: fkUnsigned),
    (Id: 357; Name: 'egressUnicastPacketTotalCount';
      Kind: fkUnsigned),
    (Id: 358; Name: 'egressBroadcastPacketTotalCount';
      Kind: fkUnsigned),
    (Id: 359; Name: 'monitoringIntervalStartMilliSeconds';
      Kind: fkMilliseconds),
    (Id: 360; Name: 'monitoringIntervalEndMilliSeconds';
      Kind: fkMilliseconds),
    (Id: 361; Name: 'portRangeStart';
      Kind: fkUnsigned),
    (Id: 362; Name: 'portRangeEnd';
      Kind: fkUnsigned),
    (Id: 363; Name: 'portRangeStepSize';
      Kind: fkUnsigned),
    (Id: 364; Name: 'portRangeNumPorts';
      Kind: fkUnsigned),
    (Id: 365; Name: 'staMacAddress';
      Kind: fkMac),
    (Id: 366; Name: 'staIPv4Address';
      Kind: fkIp),
    (Id: 367; Name: 'wtpMacAddress';
      Kind: fkMac),
    (Id: 368; Name: 'ingressInterfaceType';
      Kind: fkUnsigned),
    (Id: 369; Name: 'egressInterfaceType';
      Kind: fkUnsigned),
    (Id: 370; Name: 'rtpSequenceNumber';
      Kind: fkUnsigned),
    (Id: 371; Name: 'userName';
      Kind: fkString),
    (Id: 372; Name: 'applicationCategoryName';
      Kind: fkString),
    (Id: 373; Name: 'applicationSubCategoryName';
      Kind: fkString),
    (Id: 374; Name: 'applicationGroupName';
      Kind: fkString),
    (Id: 375; Name: 'originalFlowsPresent';
      Kind: fkUnsigned),
    (Id: 376; Name: 'originalFlowsInitiated';
      Kind: fkUnsigned),
    (Id: 377; Name: 'originalFlowsCompleted';
      Kind: fkUnsigned),
    (Id: 378; Name: 'distinctCountOfSourceIPAddress';
      Kind: fkUnsigned),
    (Id: 379; Name: 'distinctCountOfDestinationIPAddress';
      Kind: fkUnsigned),
    (Id: 380; Name: 'distinctCountOfSourceIPv4Address';
      Kind: fkUnsigned),
    (Id: 381; Name: 'distinctCountOfDestinationIPv4Address';
      Kind: fkUnsigned),
    (Id: 382; Name: 'distinctCountOfSourceIPv6Address';
      Kind: fkUnsigned),
    (Id: 383; Name: 'distinctCountOfDestinationIPv6Address';
      Kind: fkUnsigned),
    (Id: 384; Name: 'valueDistributionMethod';
      Kind: fkUnsigned),
    (Id: 385; Name: 'rfc3550JitterMilliseconds';
      Kind: fkUnsigned),
    (Id: 386; Name: 'rfc3550JitterMicroseconds';
      Kind: fkUnsigned),
    (Id: 387; Name: 'rfc3550JitterNanoseconds';
      Kind: fkUnsigned),
    (Id: 388; Name: 'dot1qDEI';
      Kind: fkBoolean),
    (Id: 389; Name: 'dot1qCustomerDEI';
      Kind: fkBoolean),
    (Id: 390; Name: 'flowSelectorAlgorithm';
      Kind: fkUnsigned),
    (Id: 391; Name: 'flowSelectedOctetDeltaCount';
      Kind: fkUnsigned),
    (Id: 392; Name: 'flowSelectedPacketDeltaCount';
      Kind: fkUnsigned),
    (Id: 393; Name: 'flowSelectedFlowDeltaCount';
      Kind: fkUnsigned),
    (Id: 394; Name: 'selectorIDTotalFlowsObserved';
      Kind: fkUnsigned),
    (Id: 395; Name: 'selectorIDTotalFlowsSelected';
      Kind: fkUnsigned),
    (Id: 396; Name: 'samplingFlowInterval';
      Kind: fkUnsigned),
    (Id: 397; Name: 'samplingFlowSpacing';
      Kind: fkUnsigned),
    (Id: 398; Name: 'flowSamplingTimeInterval';
      Kind: fkUnsigned),
    (Id: 399; Name: 'flowSamplingTimeSpacing';
      Kind: fkUnsigned),
    (Id: 400; Name: 'hashFlowDomain';
      Kind: fkUnsigned),
    (Id: 401; Name: 'transportOctetDeltaCount';
      Kind: fkUnsigned),
    (Id: 402; Name: 'transportPacketDeltaCount';
      Kind: fkUnsigned),
    (Id: 403; Name: 'originalExporterIPv4Address';
      Kind: fkIp),
    (Id: 404; Name: 'originalExporterIPv6Address';
      Kind: fkIp),
    (Id: 405; Name: 'originalObservationDomainId';
      Kind: fkUnsigned),
    (Id: 406; Name: 'intermediateProcessId';
      Kind: fkUnsigned),
    (Id: 407; Name: 'ignoredDataRecordTotalCount';
      Kind: fkUnsigned),
    (Id: 408; Name: 'dataLinkFrameType';
      Kind: fkUnsigned),
    (Id: 409; Name: 'sectionOffset';
      Kind: fkUnsigned),
    (Id: 410; Name: 'sectionExportedOctets';
      Kind: fkUnsigned),
    (Id: 411; Name: 'dot1qServiceInstanceTag';
      Kind: fkBytes),
    (Id: 412; Name: 'dot1qServiceInstanceId';
      Kind: fkUnsigned),
    (Id: 413; Name: 'dot1qServiceInstancePriority';
      Kind: fkUnsigned),
    (Id: 414; Name: 'dot1qCustomerSourceMacAddress';
      Kind: fkMac),
    (Id: 415; Name: 'dot1qCustomerDestinationMacAddress';
      Kind: fkMac),
    (Id: 417; Name: 'postLayer2OctetDeltaCount';
      Kind: fkUnsigned),
    (Id: 418; Name: 'postMCastLayer2OctetDeltaCount';
      Kind: fkUnsigned),
    (Id: 420; Name: 'postLayer2OctetTotalCount';
      Kind: fkUnsigned),
    (Id: 421; Name: 'postMCastLayer2OctetTotalCount';
      Kind: fkUnsigned),
    (Id: 422; Name: 'minimumLayer2TotalLength';
      Kind: fkUnsigned),
    (Id: 423; Name: 'maximumLayer2TotalLength';
      Kind: fkUnsigned),
    (Id: 424; Name: 'droppedLayer2OctetDeltaCount';
      Kind: fkUnsigned),
    (Id: 425; Name: 'droppedLayer2OctetTotalCount';
      Kind: fkUnsigned),
    (Id: 426; Name: 'ignoredLayer2OctetTotalCount';
      Kind: fkUnsigned),
    (Id: 427; Name: 'notSentLayer2OctetTotalCount';
      Kind: fkUnsigned),
    (Id: 428; Name: 'layer2OctetDeltaSumOfSquares';
      Kind: fkUnsigned),
    (Id: 429; Name: 'layer2OctetTotalSumOfSquares';
      Kind: fkUnsigned),
    (Id: 430; Name: 'layer2FrameDeltaCount';
      Kind: fkUnsigned),
    (Id: 431; Name: 'layer2FrameTotalCount';
      Kind: fkUnsigned),
    (Id: 432; Name: 'pseudoWireDestinationIPv4Address';
      Kind: fkIp),
    (Id: 433; Name: 'ignoredLayer2FrameTotalCount';
      Kind: fkUnsigned),
    (Id: 434; Name: 'mibObjectValueInteger';
      Kind: fkSigned),
    (Id: 435; Name: 'mibObjectValueOctetString';
      Kind: fkBytes),
    (Id: 436; Name: 'mibObjectValueOID';
      Kind: fkBytes),
    (Id: 437; Name: 'mibObjectValueBits';
      Kind: fkBytes),
    (Id: 438; Name: 'mibObjectValueIPAddress';
      Kind: fkIp),
    (Id: 439; Name: 'mibObjectValueCounter';
      Kind: fkUnsigned),
    (Id: 440; Name: 'mibObjectValueGauge';
      Kind: fkUnsigned),
    (Id: 441; Name: 'mibObjectValueTimeTicks';
      Kind: fkUnsigned),
    (Id: 442; Name: 'mibObjectValueUnsigned';
      Kind: fkUnsigned),
    (Id: 443; Name: 'mibObjectValueTable';
      Kind: fkBytes),
    (Id: 444; Name: 'mibObjectValueRow';
      Kind: fkBytes),
    (Id: 445; Name: 'mibObjectIdentifier';
      Kind: fkBytes),
    (Id: 446; Name: 'mibSubIdentifier';
      Kind: fkUnsigned),
    (Id: 447; Name: 'mibIndexIndicator';
      Kind: fkUnsigned),
    (Id: 448; Name: 'mibCaptureTimeSemantics';
      Kind: fkUnsigned),
    (Id: 449; Name: 'mibContextEngineID';
      Kind: fkBytes),
    (Id: 450; Name: 'mibContextName';
      Kind: fkString),
    (Id: 451; Name: 'mibObjectName';
      Kind: fkString),
    (Id: 452; Name: 'mibObjectDescription';
      Kind: fkString),
    (Id: 453; Name: 'mibObjectSyntax';
      Kind: fkString),
    (Id: 454; Name: 'mibModuleName';
      Kind: fkString),
    (Id: 455; Name: 'mobileIMSI';
      Kind: fkString),
    (Id: 456; Name: 'mobileMSISDN';
      Kind: fkString),
    (Id: 457; Name: 'httpStatusCode';
      Kind: fkUnsigned),
    (Id: 458; Name: 'sourceTransportPortsLimit';
      Kind: fkUnsigned),
    (Id: 459; Name: 'httpRequestMethod';
      Kind: fkString),
    (Id: 460; Name: 'httpRequestHost';
      Kind: fkString),
    (Id: 461; Name: 'httpRequestTarget';
      Kind: fkString),
    (Id: 462; Name: 'httpMessageVersion';
      Kind: fkString),
    (Id: 463; Name: 'natInstanceID';
      Kind: fkUnsigned),
    (Id: 464; Name: 'internalAddressRealm';
      Kind: fkBytes),
    (Id: 465; Name: 'externalAddressRealm';
      Kind: fkBytes),
    (Id: 466; Name: 'natQuotaExceededEvent';
      Kind: fkUnsigned),
    (Id: 467; Name: 'natThresholdEvent';
      Kind: fkUnsigned),
    (Id: 468; Name: 'httpUserAgent';
      Kind: fkString),
    (Id: 469; Name: 'httpContentType';
      Kind: fkString),
    (Id: 470; Name: 'httpReasonPhrase';
      Kind: fkString),
    (Id: 471; Name: 'maxSessionEntries';
      Kind: fkUnsigned),
    (Id: 472; Name: 'maxBIBEntries';
      Kind: fkUnsigned),
    (Id: 473; Name: 'maxEntriesPerUser';
      Kind: fkUnsigned),
    (Id: 474; Name: 'maxSubscribers';
      Kind: fkUnsigned),
    (Id: 475; Name: 'maxFragmentsPendingReassembly';
      Kind: fkUnsigned),
    (Id: 476; Name: 'addressPoolHighThreshold';
      Kind: fkUnsigned),
    (Id: 477; Name: 'addressPoolLowThreshold';
      Kind: fkUnsigned),
    (Id: 478; Name: 'addressPortMappingHighThreshold';
      Kind: fkUnsigned),
    (Id: 479; Name: 'addressPortMappingLowThreshold';
      Kind: fkUnsigned),
    (Id: 480; Name: 'addressPortMappingPerUserHighThreshold';
      Kind: fkUnsigned),
    (Id: 481; Name: 'globalAddressMappingHighThreshold';
      Kind: fkUnsigned),
    (Id: 482; Name: 'vpnIdentifier';
      Kind: fkBytes),
    (Id: 483; Name: 'bgpCommunity';
      Kind: fkUnsigned),
    (Id: 484; Name: 'bgpSourceCommunityList';
      Kind: fkBytes),
    (Id: 485; Name: 'bgpDestinationCommunityList';
      Kind: fkBytes),
    (Id: 486; Name: 'bgpExtendedCommunity';
      Kind: fkBytes),
    (Id: 487; Name: 'bgpSourceExtendedCommunityList';
      Kind: fkBytes),
    (Id: 488; Name: 'bgpDestinationExtendedCommunityList';
      Kind: fkBytes),
    (Id: 489; Name: 'bgpLargeCommunity';
      Kind: fkBytes),
    (Id: 490; Name: 'bgpSourceLargeCommunityList';
      Kind: fkBytes),
    (Id: 491; Name: 'bgpDestinationLargeCommunityList';
      Kind: fkBytes));
