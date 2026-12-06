import Foundation
import SwiftProtobuf

struct GooglePlay_DFE_ResponseWrapper: Sendable, Equatable {
    var payload: GooglePlay_DFE_Payload?
    var commands: GooglePlay_DFE_ServerCommands?
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_ResponseWrapper: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.response.ResponseWrapper"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularMessageField(value: &payload)
            case 2: try decoder.decodeSingularMessageField(value: &commands)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let payload {
            try visitor.visitSingularMessageField(value: payload, fieldNumber: 1)
        }
        if let commands {
            try visitor.visitSingularMessageField(value: commands, fieldNumber: 2)
        }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_ServerCommands: Sendable, Equatable {
    var clearCache: Bool?
    var displayErrorMessage: String = ""
    var logErrorStacktrace: String = ""
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_ServerCommands: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.response.ServerCommands"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularBoolField(value: &clearCache)
            case 2: try decoder.decodeSingularStringField(value: &displayErrorMessage)
            case 3: try decoder.decodeSingularStringField(value: &logErrorStacktrace)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let clearCache { try visitor.visitSingularBoolField(value: clearCache, fieldNumber: 1) }
        if !displayErrorMessage.isEmpty {
            try visitor.visitSingularStringField(value: displayErrorMessage, fieldNumber: 2)
        }
        if !logErrorStacktrace.isEmpty {
            try visitor.visitSingularStringField(value: logErrorStacktrace, fieldNumber: 3)
        }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_Payload: Sendable, Equatable {
    var detailsResponse: GooglePlay_DFE_DetailsResponse?
    var tocResponse: GooglePlay_DFE_TocResponse?
    var bulkDetailsResponse: GooglePlay_DFE_BulkDetailsResponse?
    var deliveryResponse: GooglePlay_DFE_DeliveryResponse?
    var uploadDeviceConfigResponse: GooglePlay_DFE_UploadDeviceConfigResponse?
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_Payload: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.response.Payload"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 2: try decoder.decodeSingularMessageField(value: &detailsResponse)
            case 6: try decoder.decodeSingularMessageField(value: &tocResponse)
            case 19: try decoder.decodeSingularMessageField(value: &bulkDetailsResponse)
            case 21: try decoder.decodeSingularMessageField(value: &deliveryResponse)
            case 28: try decoder.decodeSingularMessageField(value: &uploadDeviceConfigResponse)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let detailsResponse {
            try visitor.visitSingularMessageField(value: detailsResponse, fieldNumber: 2)
        }
        if let tocResponse {
            try visitor.visitSingularMessageField(value: tocResponse, fieldNumber: 6)
        }
        if let bulkDetailsResponse {
            try visitor.visitSingularMessageField(value: bulkDetailsResponse, fieldNumber: 19)
        }
        if let deliveryResponse {
            try visitor.visitSingularMessageField(value: deliveryResponse, fieldNumber: 21)
        }
        if let uploadDeviceConfigResponse {
            try visitor.visitSingularMessageField(value: uploadDeviceConfigResponse, fieldNumber: 28)
        }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_TocResponse: Sendable, Equatable {
    var tosToken: String = ""
    var requiresUploadDeviceConfig: Bool?
    var cookie: String = ""
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_TocResponse: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.toc.TocResponse"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 7: try decoder.decodeSingularStringField(value: &tosToken)
            case 11: try decoder.decodeSingularBoolField(value: &requiresUploadDeviceConfig)
            case 22: try decoder.decodeSingularStringField(value: &cookie)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if !tosToken.isEmpty { try visitor.visitSingularStringField(value: tosToken, fieldNumber: 7) }
        if let requiresUploadDeviceConfig {
            try visitor.visitSingularBoolField(value: requiresUploadDeviceConfig, fieldNumber: 11)
        }
        if !cookie.isEmpty { try visitor.visitSingularStringField(value: cookie, fieldNumber: 22) }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_UploadDeviceConfigRequest: Sendable, Equatable {
    var deviceConfiguration: GooglePlay_GSF_DeviceConfigurationProto?
    var manufacturer: String = ""
    var dataServiceSubscriber: GooglePlay_DFE_DataServiceSubscriber?
    var shortDescription: GooglePlay_DFE_ShortDescription?
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_UploadDeviceConfigRequest: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.device_config.UploadDeviceConfigRequest"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularMessageField(value: &deviceConfiguration)
            case 2: try decoder.decodeSingularStringField(value: &manufacturer)
            case 4: try decoder.decodeSingularMessageField(value: &dataServiceSubscriber)
            case 6: try decoder.decodeSingularMessageField(value: &shortDescription)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let deviceConfiguration {
            try visitor.visitSingularMessageField(value: deviceConfiguration, fieldNumber: 1)
        }
        if !manufacturer.isEmpty { try visitor.visitSingularStringField(value: manufacturer, fieldNumber: 2) }
        if let dataServiceSubscriber {
            try visitor.visitSingularMessageField(value: dataServiceSubscriber, fieldNumber: 4)
        }
        if let shortDescription {
            try visitor.visitSingularMessageField(value: shortDescription, fieldNumber: 6)
        }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_DataServiceSubscriber: Sendable, Equatable {
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_DataServiceSubscriber: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.device_config.DataServiceSubscriber"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while try decoder.nextFieldNumber() != nil {}
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_ShortDescription: Sendable, Equatable {
    var brand: String = ""
    var fingerprint: String = ""
    var userCount: Int32?
    var manufacturer: String = ""
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_ShortDescription: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.device_config.ShortDescription"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 2: try decoder.decodeSingularStringField(value: &brand)
            case 3: try decoder.decodeSingularStringField(value: &fingerprint)
            case 5: try decoder.decodeSingularInt32Field(value: &userCount)
            case 6: try decoder.decodeSingularStringField(value: &manufacturer)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if !brand.isEmpty { try visitor.visitSingularStringField(value: brand, fieldNumber: 2) }
        if !fingerprint.isEmpty { try visitor.visitSingularStringField(value: fingerprint, fieldNumber: 3) }
        if let userCount { try visitor.visitSingularInt32Field(value: userCount, fieldNumber: 5) }
        if !manufacturer.isEmpty { try visitor.visitSingularStringField(value: manufacturer, fieldNumber: 6) }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_UploadDeviceConfigResponse: Sendable, Equatable {
    var uploadDeviceConfigToken: String = ""
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_UploadDeviceConfigResponse: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.device_config.UploadDeviceConfigResponse"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularStringField(value: &uploadDeviceConfigToken)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if !uploadDeviceConfigToken.isEmpty {
            try visitor.visitSingularStringField(value: uploadDeviceConfigToken, fieldNumber: 1)
        }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_DetailsResponse: Sendable, Equatable {
    var docV2: GooglePlay_DFE_DocV2?
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_DetailsResponse: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.details.DetailsResponse"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 4: try decoder.decodeSingularMessageField(value: &docV2)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let docV2 {
            try visitor.visitSingularMessageField(value: docV2, fieldNumber: 4)
        }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_BulkDetailsResponse: Sendable, Equatable {
    var entry: [GooglePlay_DFE_BulkDetailsEntry] = []
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_BulkDetailsResponse: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.details.BulkDetailsResponse"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeRepeatedMessageField(value: &entry)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if !entry.isEmpty {
            try visitor.visitRepeatedMessageField(value: entry, fieldNumber: 1)
        }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_BulkDetailsRequest: Sendable, Equatable {
    var entry: [GooglePlay_DFE_BulkDetailsRequestEntry] = []
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_BulkDetailsRequest: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.details.BulkDetailsRequest"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 8: try decoder.decodeRepeatedMessageField(value: &entry)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if !entry.isEmpty {
            try visitor.visitRepeatedMessageField(value: entry, fieldNumber: 8)
        }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_BulkDetailsRequestEntry: Sendable, Equatable {
    var docid: String = ""
    var includeDetails: Bool?
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_BulkDetailsRequestEntry: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.details.BulkDetailsRequest.Entry"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularStringField(value: &docid)
            case 3: try decoder.decodeSingularBoolField(value: &includeDetails)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if !docid.isEmpty { try visitor.visitSingularStringField(value: docid, fieldNumber: 1) }
        if let includeDetails { try visitor.visitSingularBoolField(value: includeDetails, fieldNumber: 3) }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_BulkDetailsEntry: Sendable, Equatable {
    var doc: GooglePlay_DFE_DocV2?
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_BulkDetailsEntry: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.details.BulkDetailsEntry"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularMessageField(value: &doc)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let doc {
            try visitor.visitSingularMessageField(value: doc, fieldNumber: 1)
        }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_DocV2: Sendable, Equatable {
    var docid: String = ""
    var backendDocid: String = ""
    var details: GooglePlay_DFE_DocumentDetails?
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_DocV2: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.document.DocV2"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularStringField(value: &docid)
            case 2: try decoder.decodeSingularStringField(value: &backendDocid)
            case 13: try decoder.decodeSingularMessageField(value: &details)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if !docid.isEmpty { try visitor.visitSingularStringField(value: docid, fieldNumber: 1) }
        if !backendDocid.isEmpty { try visitor.visitSingularStringField(value: backendDocid, fieldNumber: 2) }
        if let details { try visitor.visitSingularMessageField(value: details, fieldNumber: 13) }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_DocumentDetails: Sendable, Equatable {
    var appDetails: GooglePlay_DFE_AppDetails?
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_DocumentDetails: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.document.DocumentDetails"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularMessageField(value: &appDetails)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let appDetails {
            try visitor.visitSingularMessageField(value: appDetails, fieldNumber: 1)
        }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_AppDetails: Sendable, Equatable {
    var versionCode: Int32?
    var versionString: String = ""
    var packageName: String = ""
    var file: [GooglePlay_DFE_FileMetadata] = []
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_AppDetails: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.document.AppDetails"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 3: try decoder.decodeSingularInt32Field(value: &versionCode)
            case 4: try decoder.decodeSingularStringField(value: &versionString)
            case 14: try decoder.decodeSingularStringField(value: &packageName)
            case 17: try decoder.decodeRepeatedMessageField(value: &file)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let versionCode { try visitor.visitSingularInt32Field(value: versionCode, fieldNumber: 3) }
        if !versionString.isEmpty { try visitor.visitSingularStringField(value: versionString, fieldNumber: 4) }
        if !packageName.isEmpty { try visitor.visitSingularStringField(value: packageName, fieldNumber: 14) }
        if !file.isEmpty { try visitor.visitRepeatedMessageField(value: file, fieldNumber: 17) }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_FileMetadata: Sendable, Equatable {
    var versionCode: Int32?
    var size: Int64?
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_FileMetadata: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.download.FileMetadata"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 2: try decoder.decodeSingularInt32Field(value: &versionCode)
            case 3: try decoder.decodeSingularInt64Field(value: &size)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let versionCode { try visitor.visitSingularInt32Field(value: versionCode, fieldNumber: 2) }
        if let size { try visitor.visitSingularInt64Field(value: size, fieldNumber: 3) }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_DeliveryResponse: Sendable, Equatable {
    var status: Int32?
    var appDeliveryData: GooglePlay_DFE_AndroidAppDeliveryData?
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_DeliveryResponse: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.download.DeliveryResponse"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularInt32Field(value: &status)
            case 2: try decoder.decodeSingularMessageField(value: &appDeliveryData)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let status { try visitor.visitSingularInt32Field(value: status, fieldNumber: 1) }
        if let appDeliveryData {
            try visitor.visitSingularMessageField(value: appDeliveryData, fieldNumber: 2)
        }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_AndroidAppDeliveryData: Sendable, Equatable {
    var downloadSize: Int64?
    var downloadURL: String = ""
    var additionalFile: [GooglePlay_DFE_AppFileMetadata] = []
    var downloadAuthCookie: [GooglePlay_DFE_HTTPCookie] = []
    var splitDeliveryData: [GooglePlay_DFE_SplitDeliveryData] = []
    var sha256: String = ""
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_AndroidAppDeliveryData: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.download.AndroidAppDeliveryData"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularInt64Field(value: &downloadSize)
            case 3: try decoder.decodeSingularStringField(value: &downloadURL)
            case 4: try decoder.decodeRepeatedMessageField(value: &additionalFile)
            case 5: try decoder.decodeRepeatedMessageField(value: &downloadAuthCookie)
            case 15: try decoder.decodeRepeatedMessageField(value: &splitDeliveryData)
            case 19: try decoder.decodeSingularStringField(value: &sha256)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let downloadSize { try visitor.visitSingularInt64Field(value: downloadSize, fieldNumber: 1) }
        if !downloadURL.isEmpty { try visitor.visitSingularStringField(value: downloadURL, fieldNumber: 3) }
        if !additionalFile.isEmpty { try visitor.visitRepeatedMessageField(value: additionalFile, fieldNumber: 4) }
        if !downloadAuthCookie.isEmpty { try visitor.visitRepeatedMessageField(value: downloadAuthCookie, fieldNumber: 5) }
        if !splitDeliveryData.isEmpty { try visitor.visitRepeatedMessageField(value: splitDeliveryData, fieldNumber: 15) }
        if !sha256.isEmpty { try visitor.visitSingularStringField(value: sha256, fieldNumber: 19) }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_AppFileMetadata: Sendable, Equatable {
    var versionCode: Int32?
    var size: Int64?
    var downloadURL: String = ""
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_AppFileMetadata: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.download.AppFileMetadata"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 2: try decoder.decodeSingularInt32Field(value: &versionCode)
            case 3: try decoder.decodeSingularInt64Field(value: &size)
            case 4: try decoder.decodeSingularStringField(value: &downloadURL)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if let versionCode { try visitor.visitSingularInt32Field(value: versionCode, fieldNumber: 2) }
        if let size { try visitor.visitSingularInt64Field(value: size, fieldNumber: 3) }
        if !downloadURL.isEmpty { try visitor.visitSingularStringField(value: downloadURL, fieldNumber: 4) }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_SplitDeliveryData: Sendable, Equatable {
    var id: String = ""
    var downloadSize: Int64?
    var downloadURL: String = ""
    var sha256: String = ""
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_SplitDeliveryData: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.download.SplitDeliveryData"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularStringField(value: &id)
            case 2: try decoder.decodeSingularInt64Field(value: &downloadSize)
            case 5: try decoder.decodeSingularStringField(value: &downloadURL)
            case 9: try decoder.decodeSingularStringField(value: &sha256)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if !id.isEmpty { try visitor.visitSingularStringField(value: id, fieldNumber: 1) }
        if let downloadSize { try visitor.visitSingularInt64Field(value: downloadSize, fieldNumber: 2) }
        if !downloadURL.isEmpty { try visitor.visitSingularStringField(value: downloadURL, fieldNumber: 5) }
        if !sha256.isEmpty { try visitor.visitSingularStringField(value: sha256, fieldNumber: 9) }
        try unknownFields.traverse(visitor: &visitor)
    }
}

struct GooglePlay_DFE_HTTPCookie: Sendable, Equatable {
    var name: String = ""
    var value: String = ""
    var unknownFields = SwiftProtobuf.UnknownStorage()

    init() {}
}

extension GooglePlay_DFE_HTTPCookie: SwiftProtobuf.Message, SwiftProtobuf._MessageImplementationBase, SwiftProtobuf._ProtoNameProviding {
    static let protoMessageName = "playapi.proto.finsky.HttpCookie"
    static let _protobuf_nameMap = SwiftProtobuf._NameMap()

    mutating func decodeMessage<D: SwiftProtobuf.Decoder>(decoder: inout D) throws {
        while let fieldNumber = try decoder.nextFieldNumber() {
            switch fieldNumber {
            case 1: try decoder.decodeSingularStringField(value: &name)
            case 2: try decoder.decodeSingularStringField(value: &value)
            default: break
            }
        }
    }

    func traverse<V: SwiftProtobuf.Visitor>(visitor: inout V) throws {
        if !name.isEmpty { try visitor.visitSingularStringField(value: name, fieldNumber: 1) }
        if !value.isEmpty { try visitor.visitSingularStringField(value: value, fieldNumber: 2) }
        try unknownFields.traverse(visitor: &visitor)
    }
}
