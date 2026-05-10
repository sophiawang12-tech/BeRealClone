import SwiftUI
import AVFoundation

struct CameraPreviewView: UIViewRepresentable {
    let previewLayer: AVCaptureVideoPreviewLayer

    func makeUIView(context: Context) -> PreviewContainerView {
        let view = PreviewContainerView()
        view.backgroundColor = .black
        previewLayer.videoGravity = .resizeAspectFill
        attach(layer: previewLayer, to: view)
        return view
    }

    func updateUIView(_ uiView: PreviewContainerView, context: Context) {
        // 视图重建后如果 layer 没贴在当前 view 上，重新挂上去
        if previewLayer.superlayer !== uiView.layer {
            attach(layer: previewLayer, to: uiView)
        }
        // 强制刷新 frame，避免布局错位
        previewLayer.frame = uiView.bounds
    }

    private func attach(layer: AVCaptureVideoPreviewLayer, to view: PreviewContainerView) {
        layer.removeFromSuperlayer()
        view.layer.addSublayer(layer)
        view.previewLayer = layer
        layer.frame = view.bounds
    }
}

final class PreviewContainerView: UIView {
    weak var previewLayer: AVCaptureVideoPreviewLayer?

    override func layoutSubviews() {
        super.layoutSubviews()
        previewLayer?.frame = bounds
    }
}
