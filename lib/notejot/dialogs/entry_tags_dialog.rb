# frozen_string_literal: true

require 'gtk4'
require 'adwaita'

module Notejot
  # Dialog for selecting tags for an entry
  class EntryTagsDialog < Adw::Window
    type_register

    signal_new('response', GLib::Signal::RUN_FIRST, nil, nil, Integer)

    attr_reader :selected_tag_uuids

    def initialize(parent, data_manager, initial_selection = [])
      super(transient_for: parent, modal: true, default_width: 400, default_height: 400)

      @data_manager = data_manager
      @selected_tag_uuids = initial_selection.dup

      add_css_class('dialog-content')
      setup_ui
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

      title_label = Gtk::Label.new('Select Tags')
      title_label.add_css_class('title-3')
      header_box.append(title_label)

      spacer = Gtk::Label.new('')
      spacer.hexpand = true
      header_box.append(spacer)

      close_button = Gtk::Button.new
      close_button.icon_name = 'window-close-symbolic'
      close_button.add_css_class('flat')
      close_button.signal_connect('clicked') do
        signal_emit('response', Gtk::ResponseType::CANCEL)
        close
      end
      header_box.append(close_button)

      handle = Gtk::WindowHandle.new
      handle.child = header_box
      container.append(handle)

      # Tag list
      scrolled = Gtk::ScrolledWindow.new
      scrolled.vexpand = true
      scrolled.set_policy(:never, :automatic)
      scrolled.margin_start = 12
      scrolled.margin_end = 12
      container.append(scrolled)

      list_box = Gtk::ListBox.new
      list_box.add_css_class('boxed-list')
      list_box.selection_mode = :none
      scrolled.child = list_box

      @data_manager.tags.each do |tag|
        row = Adw::ActionRow.new
        row.title = tag.name

        # Color indicator
        color_box = Gtk::Box.new(:horizontal, 0)
        color_box.set_size_request(24, 24)
        color_box.valign = :center

        color_area = Gtk::DrawingArea.new
        color_area.content_width = 24
        color_area.content_height = 24
        color_area.set_draw_func do |area, cr, w, h|
          r, g, b = parse_color(tag.color)
          cr.set_source_rgb(r, g, b)
          cr.arc(w / 2.0, h / 2.0, 8, 0, 2 * Math::PI)
          cr.fill
        end
        color_box.append(color_area)
        row.add_prefix(color_box)

        # Check button
        check = Gtk::CheckButton.new
        check.active = @selected_tag_uuids.include?(tag.uuid)
        check.valign = :center
        check.signal_connect('toggled') do
          if check.active?
            @selected_tag_uuids << tag.uuid unless @selected_tag_uuids.include?(tag.uuid)
          else
            @selected_tag_uuids.delete(tag.uuid)
          end
        end
        row.add_suffix(check)
        row.activatable_widget = check

        list_box.append(row)
      end

      # Buttons
      button_box = Gtk::Box.new(:horizontal, 12)
      button_box.halign = :end
      button_box.margin_top = 12
      button_box.margin_bottom = 12
      button_box.margin_start = 12
      button_box.margin_end = 12
      container.append(button_box)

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
