# frozen_string_literal: true

require 'gtk4'
require 'adwaita'

module Notejot
  # Dialog for adding or editing tags
  class AddTagDialog < Adw::Window
    type_register

    signal_new('response', GLib::Signal::RUN_FIRST, nil, nil, Integer)

    ICON_NAMES = %w[
      tag-symbolic user-bookmarks-symbolic folder-symbolic
      emblem-documents-symbolic emblem-favorite-symbolic
      emblem-important-symbolic emblem-photos-symbolic emoji-travel-symbolic
      weather-clear-night-symbolic weather-clear-symbolic
      globe-symbolic emoji-activities-symbolic emoji-love-symbolic
      network-server-symbolic mail-read-symbolic
      emoji-food-symbolic airplane-mode-symbolic
      calendar-symbolic folder-music-symbolic
      applications-games-symbolic
    ].freeze

    COLOR_PALETTE = %w[
      #e57373 #ffb74d #ffd54f #81c784 #4db6ac #4dd0e1
      #32ade6 #64b5f6 #7986cb #ba68c8 #f06292 #bcaaa4
    ].freeze

    attr_accessor :selected_color, :selected_icon_name

    def initialize(parent, editing: false)
      super(transient_for: parent, modal: true, default_width: 440)

      @selected_color = '#ffd54f'
      @selected_icon_name = 'tag-symbolic'
      @editing = editing

      add_css_class('dialog-content')
      setup_ui
    end

    def name_text
      @name_entry.text
    end

    def name_text=(text)
      @name_entry.text = text
    end

    private

    def setup_ui
      container = Gtk::Box.new(:vertical, 0)
      set_content(container)

      # Header
      header_box = Gtk::Box.new(:horizontal, 0)
      header_box.margin_top = 12
      header_box.margin_start = 12
      header_box.margin_end = 12
      header_box.margin_bottom = 12

      title_text = @editing ? 'Edit Tag' : 'Add Tag'
      title_label = Gtk::Label.new(title_text)
      title_label.add_css_class('title-3')
      header_box.append(title_label)

      spacer = Gtk::Label.new('')
      spacer.hexpand = true
      header_box.append(spacer)

      close_button = Gtk::Button.new
      close_button.icon_name = 'window-close-symbolic'
      close_button.tooltip_text = 'Close'
      close_button.add_css_class('flat')
      close_button.signal_connect('clicked') do
        signal_emit('response', Gtk::ResponseType::CANCEL)
        close
      end
      header_box.append(close_button)

      handle = Gtk::WindowHandle.new
      handle.child = header_box
      container.append(handle)

      # Main content
      main_box = Gtk::Box.new(:vertical, 12)
      main_box.margin_top = 6
      main_box.margin_bottom = 12
      main_box.margin_start = 12
      main_box.margin_end = 12
      container.append(main_box)

      # Preview
      preview_box = Gtk::Box.new(:vertical, 4)
      preview_box.halign = :center
      preview_box.margin_bottom = 12

      @preview_area = Gtk::DrawingArea.new
      @preview_area.content_width = 64
      @preview_area.content_height = 64
      @preview_area.set_draw_func do |area, cr, w, h|
        draw_preview(cr, w, h)
      end
      preview_box.append(@preview_area)

      @preview_label = Gtk::Label.new('Tag Name')
      @preview_label.add_css_class('dim-label')
      preview_box.append(@preview_label)

      main_box.append(preview_box)

      # Name and color row
      name_row = Gtk::Box.new(:horizontal, 6)

      @name_entry = Gtk::Entry.new
      @name_entry.placeholder_text = 'Tag Name'
      @name_entry.hexpand = true
      @name_entry.signal_connect('changed') do
        @preview_label.text = @name_entry.text.empty? ? 'Tag Name' : @name_entry.text
      end
      name_row.append(@name_entry)

      @color_button = Gtk::MenuButton.new
      @color_button.tooltip_text = 'Select Color'
      @color_button.add_css_class('circular')

      color_area = Gtk::DrawingArea.new
      color_area.content_width = 24
      color_area.content_height = 24
      color_area.set_draw_func do |area, cr, w, h|
        draw_color_swatch(cr, w, h, @selected_color)
      end
      @color_button.child = color_area

      # Color popover
      color_popover = Gtk::Popover.new
      @color_button.popover = color_popover

      color_flow = Gtk::FlowBox.new
      color_flow.selection_mode = :none
      color_flow.max_children_per_line = 6
      color_popover.child = color_flow

      COLOR_PALETTE.each do |color|
        btn = Gtk::Button.new
        btn.add_css_class('flat')

        swatch = Gtk::DrawingArea.new
        swatch.content_width = 32
        swatch.content_height = 32
        swatch.set_draw_func { |a, cr, w, h| draw_color_swatch(cr, w, h, color) }
        btn.child = swatch

        btn.signal_connect('clicked') do
          @selected_color = color
          color_area.queue_draw
          @preview_area.queue_draw
          color_popover.popdown
        end

        color_flow.insert(btn, -1)
      end

      name_row.append(@color_button)
      main_box.append(name_row)

      # Icon grid
      icon_flow = Gtk::FlowBox.new
      icon_flow.selection_mode = :none
      icon_flow.max_children_per_line = 8
      icon_flow.min_children_per_line = 8

      ICON_NAMES.each do |icon_name|
        btn = Gtk::Button.new
        btn.icon_name = icon_name
        btn.add_css_class('circular')
        btn.add_css_class('flat')
        btn.tooltip_text = icon_name

        btn.signal_connect('clicked') do
          @selected_icon_name = icon_name
          @preview_area.queue_draw
        end

        icon_flow.insert(btn, -1)
      end

      main_box.append(icon_flow)

      # Buttons
      button_box = Gtk::Box.new(:horizontal, 12)
      button_box.halign = :end
      button_box.margin_top = 12

      cancel_button = Gtk::Button.new(label: 'Cancel')
      cancel_button.signal_connect('clicked') do
        signal_emit('response', Gtk::ResponseType::CANCEL)
        close
      end
      button_box.append(cancel_button)

      save_button = Gtk::Button.new(label: 'Save')
      save_button.add_css_class('suggested-action')
      save_button.signal_connect('clicked') do
        signal_emit('response', Gtk::ResponseType::ACCEPT)
        close
      end
      button_box.append(save_button)

      main_box.append(button_box)
    end

    def draw_preview(cr, w, h)
      r, g, b = parse_color(@selected_color)
      cr.set_source_rgb(r, g, b)
      cr.arc(w / 2.0, h / 2.0, w / 2.0, 0, 2 * Math::PI)
      cr.fill

      # Draw icon (simplified - just show center dot)
      cr.set_source_rgb(1, 1, 1)
      cr.arc(w / 2.0, h / 2.0, 8, 0, 2 * Math::PI)
      cr.fill
    end

    def draw_color_swatch(cr, w, h, color)
      r, g, b = parse_color(color)
      cr.set_source_rgb(r, g, b)
      cr.arc(w / 2.0, h / 2.0, w / 2.0, 0, 2 * Math::PI)
      cr.fill
    end

    def parse_color(hex)
      hex = hex.delete('#')
      r = hex[0..1].to_i(16) / 255.0
      g = hex[2..3].to_i(16) / 255.0
      b = hex[4..5].to_i(16) / 255.0
      [r, g, b]
    end
  end
end
