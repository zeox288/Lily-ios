import SwiftUI
import YTMCore

/// Library's own pages, reachable offline
struct LibraryShortcuts: ToolbarContent {
    @Environment(AppModel.self) private var app

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarLeading) {
            shortcut(.history, "السجل", .history)
            shortcut(.downloaded, "التنزيلات", .downloads)
            shortcut(.folder, "ملفاتك", .yourFiles)
            if app.isSignedIn {
                Menu {
                    Button("المرفوعات") { app.open(.libraryUploads) }
                    Button("الألبومات المرفوعة") { app.open(.libraryUploadedAlbums) }
                    Button("الفنانون المرفوعون") { app.open(.libraryUploadedArtists) }
                } label: {
                    label(.upload, "المرفوعات")
                }
            }
            shortcut(.chart, "ملخص الاستماع", .replay)
            shortcut(.radar, "إصدارات جديدة", .releaseRadar)
        }
    }

    private func shortcut(_ icon: Icon, _ title: LocalizedStringResource, _ route: Route) -> some View {
        Button { app.open(route) } label: { label(icon, title) }
    }

    /// Toolbars show the icon alone, the title still reads out and fills the large content viewer
    private func label(_ icon: Icon, _ title: LocalizedStringResource) -> some View {
        Label { Text(plain: title) } icon: { Image(icon: icon) }
    }
}