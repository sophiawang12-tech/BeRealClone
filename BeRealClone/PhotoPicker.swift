import SwiftUI
import PhotosUI

struct PhotoPicker: UIViewControllerRepresentable {

    enum Selection {
        case livePhoto(PHLivePhoto)
        case staticPhoto(UIImage)
    }

    @Binding var isPresented: Bool
    let onSelect: (Selection) -> Void

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        // 只允许照片和 Live Photo（暂不支持视频，Phase 2 再加）
        config.filter = .any(of: [.images, .livePhotos])
        config.selectionLimit = 1
        config.preferredAssetRepresentationMode = .current

        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let parent: PhotoPicker

        init(parent: PhotoPicker) {
            self.parent = parent
        }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            // 关闭 picker
            DispatchQueue.main.async {
                self.parent.isPresented = false
            }

            guard let result = results.first else { return }
            let provider = result.itemProvider

            // 优先尝试加载 Live Photo
            if provider.canLoadObject(ofClass: PHLivePhoto.self) {
                provider.loadObject(ofClass: PHLivePhoto.self) { [weak self] object, _ in
                    if let livePhoto = object as? PHLivePhoto {
                        DispatchQueue.main.async {
                            self?.parent.onSelect(.livePhoto(livePhoto))
                        }
                    } else if provider.canLoadObject(ofClass: UIImage.self) {
                        // Live Photo 加载失败 → 退化到静态图
                        provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
                            if let image = object as? UIImage {
                                DispatchQueue.main.async {
                                    self?.parent.onSelect(.staticPhoto(image))
                                }
                            }
                        }
                    }
                }
            } else if provider.canLoadObject(ofClass: UIImage.self) {
                provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
                    if let image = object as? UIImage {
                        DispatchQueue.main.async {
                            self?.parent.onSelect(.staticPhoto(image))
                        }
                    }
                }
            }
        }
    }
}
