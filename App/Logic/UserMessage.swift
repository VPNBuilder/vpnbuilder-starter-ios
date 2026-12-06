import Foundation
import NetworkExtension
import VPNBuilder

/// Turns errors into short messages for people. Branches on the API's error
/// codes (`VPNBuilderError.Code`), never on the message text.
enum UserMessage {
    static func from(_ error: Error) -> String {
        if let error = error as? VPNBuilderError { return from(error) }
        if let error = error as? LocalizedError, let text = error.errorDescription { return text }
        let ns = error as NSError
        if ns.domain == NEVPNErrorDomain, let code = NEVPNError.Code(rawValue: ns.code) {
            return vpnMessage(code)
        }
        return ns.localizedDescription
    }

    static func from(_ error: VPNBuilderError) -> String {
        switch error {
        case .network(let urlError):
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
                return "You're offline. Check your connection and try again."
            case .timedOut:
                return "The server took too long to answer. Try again."
            default:
                return "Couldn't reach the server. Check your connection and try again."
            }
        case .unauthenticated:
            return "You've been signed out. Please sign in again."
        case .validationFailed:
            if let first = ["email", "password", "name", "code"].lazy.compactMap({ error.fieldErrors[$0]?.first }).first {
                return first
            }
            return error.fieldErrors.values.first?.first ?? "Please check the details you entered."
        case .rateLimited:
            let seconds = Int((error.retryAfter ?? 60).rounded(.up))
            return "Too many attempts. Try again in \(seconds) seconds."
        case .decoding, .invalidResponse:
            return "The server sent an unexpected answer. Try again later."
        case .api:
            return apiMessage(code: error.code, fallback: error.message)
        }
    }

    static func apiMessage(code: String?, fallback: String) -> String {
        typealias Code = VPNBuilderError.Code
        switch code {
        case Code.invalidCredentials: return "Wrong email or password."
        case Code.accountExists: return "There's already an account with this email. Sign in instead."
        case Code.invalidResetCode: return "That code is wrong or has expired. Request a new one."
        case Code.subscriptionRequired: return "You need an active plan to connect."
        case Code.wireguardKeyInUse: return "This device's WireGuard key clashed with another device. Tap Connect to try again with a new key."
        case Code.deviceLimit: return "You've reached your plan's device limit. Remove a device from your account and try again."
        case Code.wrongBrand: return "This account belongs to a different app."
        case Code.brandSuspended, Code.brandNotLive: return "This service isn't available right now."
        case Code.invalidAppKey: return "This app isn't set up correctly (invalid app key)."
        case Code.forbidden, Code.accessDenied: return "You don't have permission to do that."
        case Code.notFound: return "Not found. It may have been removed."
        case Code.serverError: return "Something went wrong on our side. Try again in a minute."
        default: return fallback.isEmpty ? "Something went wrong. Try again." : fallback
        }
    }

    static func vpnMessage(_ code: NEVPNError.Code) -> String {
        switch code {
        case .configurationReadWriteFailed:
            // Also what you get when the person taps "Don't Allow".
            return "The VPN configuration couldn't be saved. Tap Connect and choose Allow when iOS asks to add the VPN."
        case .configurationDisabled:
            return "The VPN is turned off in Settings > VPN. Tap Connect to turn it back on."
        case .configurationInvalid:
            return "The VPN configuration is invalid. Sign out and in again."
        case .configurationStale:
            return "The VPN configuration changed. Try again."
        case .connectionFailed:
            return "The VPN couldn't connect. Try another server."
        case .configurationUnknown:
            return "Couldn't set up the VPN. Try again."
        @unknown default:
            return "Couldn't set up the VPN. Try again."
        }
    }
}
