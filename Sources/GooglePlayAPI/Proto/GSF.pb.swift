import Foundation
import SwiftProtobuf

struct GooglePlay_GSF_AndroidCheckinRequest: Sendable, Equatable {
    var id: Int64?
    var checkin: GooglePlay_GSF_AndroidCheckinProto?
    var locale: String = ""
    var loggingID: Int64?
    var macAddress: [String] = []
    var meid: String = ""
    var accountCookie: [String] = []
    var timeZone: String = ""
    var securityToken: UInt64?
    var version: Int32?
    var serialNumber: String = ""
    var deviceConfiguration: GooglePlay_GSF_DeviceConfigurationProto?
    var macAddressType: [String] = []
    var fragment: Int32?
    var deviceDataVersionInfo: String = ""
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_GSF_AndroidCheckinRequest: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.gsf.AndroidCheckinRequest"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 2: try decoder.decodeSingularInt64Field(value: &id)
            case 4: try decoder.decodeSingularMessageField(value: &checkin)
            case 6: try decoder.decodeSingularStringField(value: &locale)
            case 7: try decoder.decodeSingularInt64Field(value: &loggingID)
            case 9: try decoder.decodeRepeatedStringField(value: &macAddress)
            case 10: try decoder.decodeSingularStringField(value: &meid)
            case 11: try decoder.decodeRepeatedStringField(value: &accountCookie)
            case 12: try decoder.decodeSingularStringField(value: &timeZone)
            case 13: try decoder.decodeSingularFixed64Field(value: &securityToken)
            case 14: try decoder.decodeSingularInt32Field(value: &version)
            case 16: try decoder.decodeSingularStringField(value: &serialNumber)
            case 18: try decoder.decodeSingularMessageField(value: &deviceConfiguration)
            case 19: try decoder.decodeRepeatedStringField(value: &macAddressType)
            case 20: try decoder.decodeSingularInt32Field(value: &fragment)
            case 25: try decoder.decodeSingularStringField(value: &deviceDataVersionInfo)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let id { try visitor.visitSingularInt64Field(value: id, fieldNumber: 2) }
        if let checkin { try visitor.visitSingularMessageField(value: checkin, fieldNumber: 4) }
        if !locale.isEmpty { try visitor.visitSingularStringField(value: locale, fieldNumber: 6) }
        if let loggingID { try visitor.visitSingularInt64Field(value: loggingID, fieldNumber: 7) }
        if !macAddress.isEmpty { try visitor.visitRepeatedStringField(value: macAddress, fieldNumber: 9) }
        if !meid.isEmpty { try visitor.visitSingularStringField(value: meid, fieldNumber: 10) }
        if !accountCookie.isEmpty { try visitor.visitRepeatedStringField(value: accountCookie, fieldNumber: 11) }
        if !timeZone.isEmpty { try visitor.visitSingularStringField(value: timeZone, fieldNumber: 12) }
        if let securityToken { try visitor.visitSingularFixed64Field(value: securityToken, fieldNumber: 13) }
        if let version { try visitor.visitSingularInt32Field(value: version, fieldNumber: 14) }
        if !serialNumber.isEmpty { try visitor.visitSingularStringField(value: serialNumber, fieldNumber: 16) }
        if let deviceConfiguration { try visitor.visitSingularMessageField(value: deviceConfiguration, fieldNumber: 18) }
        if !macAddressType.isEmpty { try visitor.visitRepeatedStringField(value: macAddressType, fieldNumber: 19) }
        if let fragment { try visitor.visitSingularInt32Field(value: fragment, fieldNumber: 20) }
        if !deviceDataVersionInfo.isEmpty { try visitor.visitSingularStringField(value: deviceDataVersionInfo, fieldNumber: 25) }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_GSF_AndroidCheckinResponse: Sendable, Equatable {
    var timeMsec: Int64?
    var androidID: UInt64?
    var securityToken: UInt64?
    var deviceDataVersionInfo: String = ""
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_GSF_AndroidCheckinResponse: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.gsf.AndroidCheckinResponse"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 3: try decoder.decodeSingularInt64Field(value: &timeMsec)
            case 7: try decoder.decodeSingularFixed64Field(value: &androidID)
            case 8: try decoder.decodeSingularFixed64Field(value: &securityToken)
            case 12: try decoder.decodeSingularStringField(value: &deviceDataVersionInfo)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let timeMsec { try visitor.visitSingularInt64Field(value: timeMsec, fieldNumber: 3) }
        if let androidID { try visitor.visitSingularFixed64Field(value: androidID, fieldNumber: 7) }
        if let securityToken { try visitor.visitSingularFixed64Field(value: securityToken, fieldNumber: 8) }
        if !deviceDataVersionInfo.isEmpty { try visitor.visitSingularStringField(value: deviceDataVersionInfo, fieldNumber: 12) }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_GSF_AndroidCheckinProto: Sendable, Equatable {
    var build: GooglePlay_GSF_AndroidBuildProto?
    var lastCheckinMsec: Int64?
    var event: [GooglePlay_GSF_AndroidEventProto] = []
    var roaming: String = ""
    var userNumber: Int32?
    var deviceType: Int32?
    var voiceCapable: Bool?
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_GSF_AndroidCheckinProto: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.gsf.AndroidCheckinProto"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularMessageField(value: &build)
            case 2: try decoder.decodeSingularInt64Field(value: &lastCheckinMsec)
            case 3: try decoder.decodeRepeatedMessageField(value: &event)
            case 8: try decoder.decodeSingularStringField(value: &roaming)
            case 9: try decoder.decodeSingularInt32Field(value: &userNumber)
            case 14: try decoder.decodeSingularInt32Field(value: &deviceType)
            case 18: try decoder.decodeSingularBoolField(value: &voiceCapable)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let build { try visitor.visitSingularMessageField(value: build, fieldNumber: 1) }
        if let lastCheckinMsec { try visitor.visitSingularInt64Field(value: lastCheckinMsec, fieldNumber: 2) }
        if !event.isEmpty { try visitor.visitRepeatedMessageField(value: event, fieldNumber: 3) }
        if !roaming.isEmpty { try visitor.visitSingularStringField(value: roaming, fieldNumber: 8) }
        if let userNumber { try visitor.visitSingularInt32Field(value: userNumber, fieldNumber: 9) }
        if let deviceType { try visitor.visitSingularInt32Field(value: deviceType, fieldNumber: 14) }
        if let voiceCapable { try visitor.visitSingularBoolField(value: voiceCapable, fieldNumber: 18) }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_GSF_AndroidBuildProto: Sendable, Equatable {
    var id: String = ""
    var product: String = ""
    var carrier: String = ""
    var bootloader: String = ""
    var client: String = ""
    var timestamp: Int64?
    var googleServices: Int32?
    var device: String = ""
    var sdkVersion: Int32?
    var model: String = ""
    var manufacturer: String = ""
    var buildProduct: String = ""
    var otaInstalled: Bool?
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_GSF_AndroidBuildProto: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.gsf.AndroidBuildProto"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularStringField(value: &id)
            case 2: try decoder.decodeSingularStringField(value: &product)
            case 3: try decoder.decodeSingularStringField(value: &carrier)
            case 5: try decoder.decodeSingularStringField(value: &bootloader)
            case 6: try decoder.decodeSingularStringField(value: &client)
            case 7: try decoder.decodeSingularInt64Field(value: &timestamp)
            case 8: try decoder.decodeSingularInt32Field(value: &googleServices)
            case 9: try decoder.decodeSingularStringField(value: &device)
            case 10: try decoder.decodeSingularInt32Field(value: &sdkVersion)
            case 11: try decoder.decodeSingularStringField(value: &model)
            case 12: try decoder.decodeSingularStringField(value: &manufacturer)
            case 13: try decoder.decodeSingularStringField(value: &buildProduct)
            case 14: try decoder.decodeSingularBoolField(value: &otaInstalled)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if !id.isEmpty { try visitor.visitSingularStringField(value: id, fieldNumber: 1) }
        if !product.isEmpty { try visitor.visitSingularStringField(value: product, fieldNumber: 2) }
        if !carrier.isEmpty { try visitor.visitSingularStringField(value: carrier, fieldNumber: 3) }
        if !bootloader.isEmpty { try visitor.visitSingularStringField(value: bootloader, fieldNumber: 5) }
        if !client.isEmpty { try visitor.visitSingularStringField(value: client, fieldNumber: 6) }
        if let timestamp { try visitor.visitSingularInt64Field(value: timestamp, fieldNumber: 7) }
        if let googleServices { try visitor.visitSingularInt32Field(value: googleServices, fieldNumber: 8) }
        if !device.isEmpty { try visitor.visitSingularStringField(value: device, fieldNumber: 9) }
        if let sdkVersion { try visitor.visitSingularInt32Field(value: sdkVersion, fieldNumber: 10) }
        if !model.isEmpty { try visitor.visitSingularStringField(value: model, fieldNumber: 11) }
        if !manufacturer.isEmpty { try visitor.visitSingularStringField(value: manufacturer, fieldNumber: 12) }
        if !buildProduct.isEmpty { try visitor.visitSingularStringField(value: buildProduct, fieldNumber: 13) }
        if let otaInstalled { try visitor.visitSingularBoolField(value: otaInstalled, fieldNumber: 14) }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_GSF_AndroidEventProto: Sendable, Equatable {
    var tag: String = ""
    var value: String = ""
    var timeMsec: Int64?
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_GSF_AndroidEventProto: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.gsf.AndroidEventProto"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularStringField(value: &tag)
            case 2: try decoder.decodeSingularStringField(value: &value)
            case 3: try decoder.decodeSingularInt64Field(value: &timeMsec)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if !tag.isEmpty { try visitor.visitSingularStringField(value: tag, fieldNumber: 1) }
        if !value.isEmpty { try visitor.visitSingularStringField(value: value, fieldNumber: 2) }
        if let timeMsec { try visitor.visitSingularInt64Field(value: timeMsec, fieldNumber: 3) }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_GSF_DeviceConfigurationProto: Sendable, Equatable {
    var touchScreen: Int32?
    var keyboard: Int32?
    var navigation: Int32?
    var screenLayout: Int32?
    var hasHardKeyboard: Bool?
    var hasFiveWayNavigation: Bool?
    var screenDensity: Int32?
    var glEsVersion: Int32?
    var systemSharedLibrary: [String] = []
    var systemAvailableFeature: [String] = []
    var nativePlatform: [String] = []
    var screenWidth: Int32?
    var screenHeight: Int32?
    var systemSupportedLocale: [String] = []
    var maxApkDownloadSizeMb: Int32?
    var smallestScreenWidthDp: Int32?
    var lowRamDevice: Bool?
    var totalMemoryBytes: Int64?
    var maxNumOfCpuCores: Int32?
    var newSystemAvailableFeature: [GooglePlay_GSF_DeviceFeatureWithGLVersion] = []
    var screenLayout2: Int32?
    var keyguardDeviceSecure: Bool?
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_GSF_DeviceConfigurationProto: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.gsf.DeviceConfigurationProto"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularInt32Field(value: &touchScreen)
            case 2: try decoder.decodeSingularInt32Field(value: &keyboard)
            case 3: try decoder.decodeSingularInt32Field(value: &navigation)
            case 4: try decoder.decodeSingularInt32Field(value: &screenLayout)
            case 5: try decoder.decodeSingularBoolField(value: &hasHardKeyboard)
            case 6: try decoder.decodeSingularBoolField(value: &hasFiveWayNavigation)
            case 7: try decoder.decodeSingularInt32Field(value: &screenDensity)
            case 8: try decoder.decodeSingularInt32Field(value: &glEsVersion)
            case 9: try decoder.decodeRepeatedStringField(value: &systemSharedLibrary)
            case 10: try decoder.decodeRepeatedStringField(value: &systemAvailableFeature)
            case 11: try decoder.decodeRepeatedStringField(value: &nativePlatform)
            case 12: try decoder.decodeSingularInt32Field(value: &screenWidth)
            case 13: try decoder.decodeSingularInt32Field(value: &screenHeight)
            case 14: try decoder.decodeRepeatedStringField(value: &systemSupportedLocale)
            case 17: try decoder.decodeSingularInt32Field(value: &maxApkDownloadSizeMb)
            case 18: try decoder.decodeSingularInt32Field(value: &smallestScreenWidthDp)
            case 19: try decoder.decodeSingularBoolField(value: &lowRamDevice)
            case 20: try decoder.decodeSingularInt64Field(value: &totalMemoryBytes)
            case 21: try decoder.decodeSingularInt32Field(value: &maxNumOfCpuCores)
            case 26: try decoder.decodeRepeatedMessageField(value: &newSystemAvailableFeature)
            case 27: try decoder.decodeSingularInt32Field(value: &screenLayout2)
            case 28: try decoder.decodeSingularBoolField(value: &keyguardDeviceSecure)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let touchScreen { try visitor.visitSingularInt32Field(value: touchScreen, fieldNumber: 1) }
        if let keyboard { try visitor.visitSingularInt32Field(value: keyboard, fieldNumber: 2) }
        if let navigation { try visitor.visitSingularInt32Field(value: navigation, fieldNumber: 3) }
        if let screenLayout { try visitor.visitSingularInt32Field(value: screenLayout, fieldNumber: 4) }
        if let hasHardKeyboard { try visitor.visitSingularBoolField(value: hasHardKeyboard, fieldNumber: 5) }
        if let hasFiveWayNavigation { try visitor.visitSingularBoolField(value: hasFiveWayNavigation, fieldNumber: 6) }
        if let screenDensity { try visitor.visitSingularInt32Field(value: screenDensity, fieldNumber: 7) }
        if let glEsVersion { try visitor.visitSingularInt32Field(value: glEsVersion, fieldNumber: 8) }
        if !systemSharedLibrary.isEmpty { try visitor.visitRepeatedStringField(value: systemSharedLibrary, fieldNumber: 9) }
        if !systemAvailableFeature.isEmpty { try visitor.visitRepeatedStringField(value: systemAvailableFeature, fieldNumber: 10) }
        if !nativePlatform.isEmpty { try visitor.visitRepeatedStringField(value: nativePlatform, fieldNumber: 11) }
        if let screenWidth { try visitor.visitSingularInt32Field(value: screenWidth, fieldNumber: 12) }
        if let screenHeight { try visitor.visitSingularInt32Field(value: screenHeight, fieldNumber: 13) }
        if !systemSupportedLocale.isEmpty { try visitor.visitRepeatedStringField(value: systemSupportedLocale, fieldNumber: 14) }
        if let maxApkDownloadSizeMb { try visitor.visitSingularInt32Field(value: maxApkDownloadSizeMb, fieldNumber: 17) }
        if let smallestScreenWidthDp { try visitor.visitSingularInt32Field(value: smallestScreenWidthDp, fieldNumber: 18) }
        if let lowRamDevice { try visitor.visitSingularBoolField(value: lowRamDevice, fieldNumber: 19) }
        if let totalMemoryBytes { try visitor.visitSingularInt64Field(value: totalMemoryBytes, fieldNumber: 20) }
        if let maxNumOfCpuCores { try visitor.visitSingularInt32Field(value: maxNumOfCpuCores, fieldNumber: 21) }
        if !newSystemAvailableFeature.isEmpty {
            try visitor.visitRepeatedMessageField(value: newSystemAvailableFeature, fieldNumber: 26)
        }
        if let screenLayout2 { try visitor.visitSingularInt32Field(value: screenLayout2, fieldNumber: 27) }
        if let keyguardDeviceSecure { try visitor.visitSingularBoolField(value: keyguardDeviceSecure, fieldNumber: 28) }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_GSF_DeviceFeatureWithGLVersion: Sendable, Equatable {
    var name: String = ""
    var glEsVersion: Int32?
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_GSF_DeviceFeatureWithGLVersion: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.gsf.DeviceConfigurationProto.FeatureWithGLVersion"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularStringField(value: &name)
            case 2: try decoder.decodeSingularInt32Field(value: &glEsVersion)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if !name.isEmpty { try visitor.visitSingularStringField(value: name, fieldNumber: 1) }
        if let glEsVersion { try visitor.visitSingularInt32Field(value: glEsVersion, fieldNumber: 2) }
        try unknownFields.traverse(visitor: &visitor)
    }
}
