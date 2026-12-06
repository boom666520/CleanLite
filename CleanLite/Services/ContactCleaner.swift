import Foundation
import Contacts

struct ContactGroup: Identifiable {
    let id: String
    let contacts: [CNContact]

    var displayName: String {
        guard let first = contacts.first else { return "未命名" }
        let name = CNContactFormatter.string(from: first, style: .fullName) ?? ""
        return name.isEmpty ? "未命名" : name
    }

    var phonePreview: String {
        contacts.first?.phoneNumbers.first?.value.stringValue ?? ""
    }
}

@MainActor
final class ContactScanner: ObservableObject {
    @Published var groups: [ContactGroup] = []
    @Published var isScanning = false
    @Published var errorText: String?
    @Published var hasScanned = false

    func scan() async {
        isScanning = true
        defer { isScanning = false }

        let store = CNContactStore()
        if CNContactStore.authorizationStatus(for: .contacts) != .authorized {
            let granted = (try? await store.requestAccess(for: .contacts)) ?? false
            guard granted else {
                errorText = "没有通讯录权限，请到设置里开启"
                return
            }
        }

        let keys: [CNKeyDescriptor] = [
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactIdentifierKey as CNKeyDescriptor
        ]

        let request = CNContactFetchRequest(keysToFetch: keys)
        var contacts: [CNContact] = []
        do {
            try store.enumerateContacts(with: request) { contact, _ in
                if !contact.phoneNumbers.isEmpty {
                    contacts.append(contact)
                }
            }
        } catch {
            errorText = "读取通讯录失败：\(error.localizedDescription)"
            return
        }

        // 用「号码后 7 位以上」作为归并键，命中即认为同一人可能重复
        var map: [String: [CNContact]] = [:]
        for contact in contacts {
            for phone in contact.phoneNumbers {
                let key = Self.normalize(phone.value.stringValue)
                if key.count >= 7 {
                    map[key, default: []].append(contact)
                    break
                }
            }
        }

        var seen = Set<String>()
        var result: [ContactGroup] = []
        for (key, members) in map where members.count > 1 {
            let unique = members.filter { seen.insert($0.identifier).inserted }
            guard unique.count > 1 else { continue }
            result.append(ContactGroup(id: key, contacts: unique))
        }

        groups = result.sorted { $0.contacts.count > $1.contacts.count }
        hasScanned = true
    }

    nonisolated static func normalize(_ phone: String) -> String {
        phone.filter { $0.isNumber }
    }
}

enum ContactCleaner {
    /// 保留第一个（最完整的那个），删除其余。
    static func delete(keeping first: CNContact, removing others: [CNContact]) throws {
        let store = CNContactStore()
        let save = CNSaveRequest()

        for contact in others where contact.identifier != first.identifier {
            guard let mutable = contact.mutableCopy() as? CNMutableContact else { continue }
            save.delete(mutable)
        }

        try store.execute(save)
    }
}