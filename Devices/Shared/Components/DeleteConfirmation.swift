import SwiftUI

extension View {
    /// The prototype's "Remover dispositivo?" modal, as a native alert.
    func deleteConfirmation(for device: Binding<Device?>, onConfirm: @escaping (Device) -> Void) -> some View {
        alert("Remover dispositivo?", isPresented: Binding(
            get: { device.wrappedValue != nil },
            set: {
                if !$0 {
                    device.wrappedValue = nil
                }
            }
        ), presenting: device.wrappedValue) { target in
            Button("Remover", role: .destructive) { onConfirm(target) }
            Button("Cancelar", role: .cancel) {}
        } message: { target in
            Text("Você tem certeza que deseja remover “\(target.name)”?")
        }
    }
}
