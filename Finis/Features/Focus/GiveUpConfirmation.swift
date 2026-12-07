import SwiftUI

extension View {
    /// The one confirmation before abandoning a session, shared by the Focus page and the Deep Focus shield.
    func giveUpConfirmation(isPresented: Binding<Bool>, giveUp: @escaping () -> Void) -> some View {
        confirmationDialog("Give up this focus session?", isPresented: isPresented, titleVisibility: .visible) {
            Button("Give Up", role: .destructive, action: giveUp)
            Button("Keep Focusing", role: .cancel) {}
        } message: {
            Text("Leaving now means this session earns no asteroids.")
        }
    }
}
