# frozen_string_literal: true

# 棚QRラベルの表示・印刷用ページ（検品で棚に貼るQRを確認する）。
# QRペイロードとSVG生成は Shelf#qr_payload と QrCodeSvg が担う。
class ShelfQrLabelsController < ApplicationController
  def show
    shelves = Shelf.ordered.includes(location: :warehouse)
    render inertia: "shelves/qr_labels", props: {
      shelves: shelves.map { |shelf|
        {
          id: shelf.id,
          warehouse_label: "#{shelf.location.warehouse.code} #{shelf.location.warehouse.name}",
          location_label: shelf.location.label,
          code: shelf.code,
          name: shelf.name || "",
          qr_payload: shelf.qr_payload,
          qr_svg: QrCodeSvg.call(shelf.qr_payload, module_size: 4)
        }
      }
    }
  end
end
