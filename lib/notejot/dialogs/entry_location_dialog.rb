# frozen_string_literal: true

require 'gtk4'
require 'adwaita'

module Notejot
  # Dialog for setting entry location
  class EntryLocationDialog < Adw::Window
    type_register

    signal_new('response', GLib::Signal::RUN_FIRST, nil, nil, Integer)

    attr_reader :location_text

    def initialize(parent, initial_location = '')
      super(transient_for: parent, modal: true, default_width: 400)

      @location_text = initial_location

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

      title_label = Gtk::Label.new('Set Location')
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

      # Content
      content_box = Gtk::Box.new(:vertical, 12)
      content_box.margin_start = 12
      content_box.margin_end = 12
      content_box.margin_bottom = 12
      container.append(content_box)

      # Location entry
      @location_entry = Gtk::Entry.new
      @location_entry.placeholder_text = 'Enter address or location...'
      @location_entry.text = @location_text
      @location_entry.hexpand = true
      content_box.append(@location_entry)

      # Info label
      info = Gtk::Label.new('Location will be geocoded when you save the entry')
      info.add_css_class('dim-label')
      info.wrap = true
      info.xalign = 0
      content_box.append(info)

      # Buttons
      button_box = Gtk::Box.new(:horizontal, 12)
      button_box.halign = :end
      button_box.margin_top = 12
      content_box.append(button_box)

      clear_button = Gtk::Button.new(label: 'Clear')
      clear_button.add_css_class('destructive-action')
      clear_button.signal_connect('clicked') do
        @location_entry.text = ''
      end
      button_box.append(clear_button)

      cancel_button = Gtk::Button.new(label: 'Cancel')
      cancel_button.signal_connect('clicked') do
        signal_emit('response', Gtk::ResponseType::CANCEL)
        close
      end
      button_box.append(cancel_button)

      save_button = Gtk::Button.new(label: 'Save')
      save_button.add_css_class('suggested-action')
      save_button.signal_connect('clicked') do
        @location_text = @location_entry.text
        signal_emit('response', Gtk::ResponseType::ACCEPT)
        close
      end
      button_box.append(save_button)
    end
  end
end
