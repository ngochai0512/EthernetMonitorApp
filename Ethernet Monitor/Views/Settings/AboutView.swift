//
//  AboutView.swift
//  Ethernet Monitor
//
//  About panel with a downsampled app icon.
//
//  Created by Ngọc Hải on 28/8/26.
//

import SwiftUI
import ImageIO

struct AboutView: View {
	var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—" }
	var buildNumber: String { Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—" }
	@State private var thumb: NSImage? // Small cached thumbnail; the full icon is far larger.
	
	var body: some View {
		HStack(alignment: .top, spacing: 20) {
			Group {
				if let thumb {
					Image(nsImage: thumb)
						.resizable()
						.frame(width: 96, height: 96)
						.clipShape(RoundedRectangle(cornerRadius: 20))
				} else if let img = NSImage(named: "EthernetApp") {
					// Fallback while the thumbnail builds.
					Image(nsImage: img)
						.resizable()
						.frame(width: 96, height: 96)
						.clipShape(RoundedRectangle(cornerRadius: 20))
				}
			}
			.task {
				thumb = Self.makeThumb(named: "EthernetApp", maxPixel: 256)
			}
			
			VStack(alignment: .leading, spacing: 4) {
				Text("Ethernet Monitor")
					.font(.system(size: 26, weight: .bold))
				
				Text("Version \(version) (\(buildNumber))")
					.font(.system(size: 13))
					.foregroundStyle(.secondary)
				
				Spacer()
					.frame(height: 12)
				
				Text("Live Ethernet status, rates\nand link health for your Mac.")
					.font(.system(size: 12))
					.foregroundStyle(.secondary)
				
				Spacer()
					.frame(height: 12)
				
				HStack(spacing: 12) {
					Link("GitHub", destination: URL(string: "https://github.com/ngochai0512")!)
						.font(.system(size: 12))
					Text("Website")
						.font(.system(size: 12))
				}
				
				Spacer()
					.frame(height: 8)
				
				Text("© 2026 Ngoc Hari")
					.font(.system(size: 11))
					.foregroundStyle(.tertiary)
				
				Text("Built by a Hanoian student.")
					.font(.system(size: 11))
					.foregroundStyle(.secondary)
			}
		}
		.padding(24)
		.frame(width: 420, alignment: .leading)
	}
	
	// Downsampled thumbnail: ~0.25MB instead of ~4MB at full size.
	static func makeThumb(named: String, maxPixel: Int) -> NSImage? {
		guard let url = Bundle.main.url(forResource: named, withExtension: nil) else {
			guard let img = NSImage(named: named), let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
				return nil
			}
			
			return NSImage(cgImage: cg, size: NSSize(width: maxPixel, height: maxPixel))
		}
		guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else {
			return nil
		}
		
		let opts: [CFString: Any] = [
			kCGImageSourceCreateThumbnailFromImageIfAbsent: true,
			kCGImageSourceThumbnailMaxPixelSize: maxPixel,
			kCGImageSourceCreateThumbnailWithTransform: true
		]
		guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else {
			return nil
		}
		
		return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
	}
}
#Preview {
    AboutView()
		.frame(width: 400, height: 400)
}
