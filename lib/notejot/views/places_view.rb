# frozen_string_literal: true

require 'gtk4'
require 'adwaita'

module Notejot
  # Places view showing entries on a map
  class PlacesView < Gtk::Box
    def initialize(data_manager)
      super(orientation: :vertical, spacing: 0)

      @data_manager = data_manager

      hexpand = true
      vexpand = true
      add_css_class('places-view')

      setup_ui
    end

    def refresh_pins
      update_locations_list
    end

    private

    def setup_ui
      # Header bar
      header_bar = Adw::HeaderBar.new
      header_bar.show_start_title_buttons = false
      append(header_bar)

      # Content
      content = Gtk::Box.new(:vertical, 12)
      content.margin_start = 24
      content.margin_end = 24
      content.margin_top = 24
      content.margin_bottom = 24
      content.vexpand = true
      append(content)

      title = Gtk::Label.new('Places')
      title.add_css_class('title-1')
      title.halign = :start
      content.append(title)

      subtitle = Gtk::Label.new('Entries with location data')
      subtitle.add_css_class('dim-label')
      subtitle.halign = :start
      content.append(subtitle)

      # Scrolled list of locations
      scrolled = Gtk::ScrolledWindow.new
      scrolled.vexpand = true
      scrolled.set_policy(:never, :automatic)
      content.append(scrolled)

      @locations_list = Gtk::ListBox.new
      @locations_list.add_css_class('boxed-list')
      @locations_list.selection_mode = :none
      scrolled.child = @locations_list

      update_locations_list
    end

    def update_locations_list
      # Clear existing
      child = @locations_list.first_child
      while child
        next_child = child.next_sibling
        @locations_list.remove(child)
        child = next_child
      end

      locations = @data_manager.get_unique_locations

      if locations.empty?
        empty_row = Adw::ActionRow.new
        empty_row.title = 'No locations yet'
        empty_row.subtitle = 'Add location data to your entries to see them here'
        @locations_list.append(empty_row)
        return
      end

      locations.each do |entry|
        row = Adw::ActionRow.new
        row.title = entry.location_address || 'Unknown location'
        row.subtitle = "#{entry.title} - #{entry.date.strftime('%B %d, %Y')}"

        # Location icon
        icon = Gtk::Image.new(icon_name: 'mark-location-symbolic')
        row.add_prefix(icon)

        # Coordinates
        if entry.latitude && entry.longitude
          coords = Gtk::Label.new("#{entry.latitude.round(4)}, #{entry.longitude.round(4)}")
          coords.add_css_class('dim-label')
          coords.valign = :center
          row.add_suffix(coords)
        end

        @locations_list.append(row)
      end
    end
  end
end
