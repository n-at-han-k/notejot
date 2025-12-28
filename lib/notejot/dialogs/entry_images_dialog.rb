# frozen_string_literal: true

require 'gtk4'
require 'adwaita'

module Notejot
  # Dialog for managing entry images
  class EntryImagesDialog < Adw::Window
    type_register

    signal_new('response', GLib::Signal::RUN_FIRST, nil, nil, Integer)

    attr_reader :image_paths

    def initialize(parent, initial_images = [])
      super(transient_for: parent, modal: true, default_width: 500, default_height: 400)

      @image_paths = initial_images.dup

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

      title_label = Gtk::Label.new('Manage Images')
      title_label.add_css_class('title-3')
      header_box.append(title_label)

      spacer = Gtk::Label.new('')
      spacer.hexpand = true
      header_box.append(spacer)

      # Add image button
      add_button = Gtk::Button.new
      add_button.icon_name = 'list-add-symbolic'
      add_button.tooltip_text = 'Add Image'
      add_button.add_css_class('flat')
      add_button.signal_connect('clicked') { show_file_chooser }
      header_box.append(add_button)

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

      # Image grid
      scrolled = Gtk::ScrolledWindow.new
      scrolled.vexpand = true
      scrolled.set_policy(:never, :automatic)
      scrolled.margin_start = 12
      scrolled.margin_end = 12
      container.append(scrolled)

      @images_box = Gtk::FlowBox.new
      @images_box.selection_mode = :none
      @images_box.max_children_per_line = 4
      @images_box.column_spacing = 12
      @images_box.row_spacing = 12
      scrolled.child = @images_box

      refresh_images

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

    def refresh_images
      # Clear existing
      child = @images_box.first_child
      while child
        next_child = child.next_sibling
        @images_box.remove(child)
        child = next_child
      end

      @image_paths.each_with_index do |path, index|
        next unless File.exist?(path)

        card = Gtk::Box.new(:vertical, 4)
        card.add_css_class('card')
        card.set_size_request(100, 120)

        # Image
        begin
          pixbuf = GdkPixbuf::Pixbuf.new(file: path, width: 80, height: 80, preserve_aspect_ratio: true)
          texture = Gdk::Texture.for_pixbuf(pixbuf)
          image = Gtk::Image.new
          image.set_from_paintable(texture)
          image.set_size_request(80, 80)
          card.append(image)
        rescue StandardError
          placeholder = Gtk::Image.new(icon_name: 'image-x-generic-symbolic', pixel_size: 48)
          card.append(placeholder)
        end

        # Remove button
        remove_btn = Gtk::Button.new
        remove_btn.icon_name = 'user-trash-symbolic'
        remove_btn.add_css_class('flat')
        remove_btn.add_css_class('circular')
        remove_btn.halign = :center
        remove_btn.signal_connect('clicked') do
          @image_paths.delete_at(index)
          refresh_images
        end
        card.append(remove_btn)

        @images_box.append(card)
      end

      # Show empty state if no images
      if @image_paths.empty?
        empty_label = Gtk::Label.new('No images')
        empty_label.add_css_class('dim-label')
        @images_box.append(empty_label)
      end
    end

    def show_file_chooser
      return if @image_paths.length >= 4

      dialog = Gtk::FileChooserDialog.new(
        title: 'Select Image',
        parent: self,
        action: :open,
        buttons: [['Cancel', Gtk::ResponseType::CANCEL], ['Open', Gtk::ResponseType::ACCEPT]]
      )

      # File filter for images
      filter = Gtk::FileFilter.new
      filter.name = 'Images'
      filter.add_mime_type('image/*')
      dialog.add_filter(filter)

      dialog.signal_connect('response') do |dlg, response|
        if response == Gtk::ResponseType::ACCEPT
          file = dlg.file
          @image_paths << file.path if file
          refresh_images
        end
        dlg.close
      end

      dialog.present
    end
  end
end
