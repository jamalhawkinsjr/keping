import Foundation
import UserNotifications

final class LocalNotificationService: Sendable {
    static let shared = LocalNotificationService()

    func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    func scheduleCreditCardReminders(
        walletID: UUID,
        walletName: String,
        isCreditCard: Bool,
        dueDay: Int?
    ) async {
        guard isCreditCard, let dueDay else {
            cancelCreditCardReminders(for: walletID)
            return
        }

        let granted = await requestAuthorization()
        guard granted else { return }

        cancelCreditCardReminders(for: walletID)

        let clampedDueDay = min(max(dueDay, 1), 28)
        let reminderDay = clampedDueDay > 3 ? clampedDueDay - 3 : 28 - (3 - clampedDueDay)

        await scheduleMonthlyReminder(
            identifier: "cc-h3-\(walletID.uuidString)",
            title: "Pengingat Tagihan \(walletName)",
            body: "Jatuh tempo kartu kredit \(walletName) dalam 3 hari (tanggal \(clampedDueDay)).",
            day: reminderDay
        )

        await scheduleMonthlyReminder(
            identifier: "cc-h0-\(walletID.uuidString)",
            title: "Jatuh Tempo Hari Ini: \(walletName)",
            body: "Tagihan kartu kredit \(walletName) jatuh tempo hari ini. Catat pembayaran di Keping.",
            day: clampedDueDay
        )
    }

    func cancelCreditCardReminders(for walletID: UUID) {
        let ids = [
            "cc-h3-\(walletID.uuidString)",
            "cc-h0-\(walletID.uuidString)"
        ]
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    private func scheduleMonthlyReminder(identifier: String, title: String, body: String, day: Int) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        var dateComponents = DateComponents()
        dateComponents.day = day
        dateComponents.hour = 9
        dateComponents.minute = 0

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try? await UNUserNotificationCenter.current().add(request)
    }
}
