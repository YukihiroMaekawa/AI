# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Artists and venues" do
  it "creates artists and venues with screen-scoped audit logs" do
    expect {
      post artists_path, params: { artist: { code: "ART-NEW", name: "新バンド" } }
    }.to change(Artist, :count).by(1)
    expect(response).to redirect_to(artists_path)
    expect(AuditLog.where(feature: "artists", action: "created").last.subject_label)
      .to eq("アーティスト ART-NEW 新バンド")

    expect {
      post venues_path, params: { venue: { code: "VEN-NEW", name: "新会場" } }
    }.to change(Venue, :count).by(1)
    expect(response).to redirect_to(venues_path)
    expect(AuditLog.where(feature: "venues", action: "created").last.subject_label)
      .to eq("会場 VEN-NEW 新会場")
  end

  it "keeps artist and venue codes immutable on update" do
    artist = artists(:tour_artist)
    venue = venues(:tokyo_dome)

    patch artist_path(artist), params: { artist: { code: "CHANGED", name: "更新バンド" } }
    patch venue_path(venue), params: { venue: { code: "CHANGED", name: "更新会場" } }

    expect(artist.reload).to have_attributes(code: "ART-001", name: "更新バンド")
    expect(venue.reload).to have_attributes(code: "VEN-001", name: "更新会場")
  end
end
