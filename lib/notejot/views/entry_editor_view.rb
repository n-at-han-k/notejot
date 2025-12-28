# frozen_string_literal: true

require 'gtk4'
require 'adwaita'

require_relative '../dialogs/entry_tags_dialog'
require_relative '../dialogs/entry_images_dialog'
require_relative '../dialogs/entry_location_dialog'

module Notejot
  # View for editing entries
  class EntryEditorView < Gtk::Box
    type_register

    signal_new('saved', GLib::Signal::RUN_FIRST, nil, nil, GLib::Type['gpointer'], GLib::Type['gboolean'])
    signal_new('cancelled', GLib::Signal::RUN_FIRST, nil, nil)

    attr_reader :image_paths, :selected_tag_uuids

    def initialize(data_manager)
      super(orientation: :vertical, spacing: 0)

      @data_manager = data_manager
      @image_paths = []
      @selected_tag_uuids = []
      @editing_entry = nil
      @is_new = true
      @dirty = false

      add_css_class('entry-editor')
      setup_ui
    end

    def title_text
      @title_entry.text
    end

    def content_text
      buffer = @content_view.buffer
      buffer.get_text(buffer.start_iter, buffer.end_iter, false)
    end

    def location_text
      @location_text || ''
    end

    def load_entry(entry)
      @editing_entry = entry
      @is_new = entry.nil?
      @image_paths = []
      @selected_tag_uuids = []

      if entry.nil?
        @title_entry.text = ''
        @content_view.buffer.text = ''
        @location_text = ''
      else
        @title_entry.text = entry.title
        @content_view.buffer.text = entry.content
        @location_text = entry.location_address || ''
        @selected_tag_uuids = entry.tag_uuids.dup
        @image_paths = entry.image_paths.first(4).dup
      end

      reset_dirty
      update_indicators
    end

    def preselect_tag(tag_uuid)
      return if @selected_tag_uuids.include?(tag_uuid)

      @selected_tag_uuids << tag_uuid
      mark_dirty
    end

    def dirty?
      @dirty
    end

    def clear_dirty
      reset_dirty
    end

    private

    def setup_ui
      # Header bar
      header_bar = Adw::HeaderBar.new
      header_bar.show_start_title_buttons = false
      append(header_bar)

      # Toolbar
      toolbar = Gtk::CenterBox.new
      toolbar.margin_start = 18
      toolbar.margin_end = 18
      toolbar.margin_bottom = 12
      append(toolbar)

      # Back button
      @cancel_button = Gtk::Button.new
      @cancel_button.icon_name = 'go-previous-symbolic'
      @cancel_button.tooltip_text = 'Back'
      @cancel_button.add_css_class('flat')
      @cancel_button.signal_connect('clicked') { signal_emit('cancelled') }
      toolbar.start_widget = @cancel_button

      # Center controls
      center = Gtk::Box.new(:horizontal, 8)
      center.halign = :center

      tags_btn = Gtk::Button.new
      tags_btn.icon_name = 'tag-symbolic'
      tags_btn.tooltip_text = 'Edit Tags'
      tags_btn.add_css_class('flat')
      tags_btn.signal_connect('clicked') { show_tags_dialog }
      center.append(tags_btn)

      images_btn = Gtk::Button.new
      images_btn.icon_name = 'image-x-generic-symbolic'
      images_btn.tooltip_text = 'Manage Images'
      images_btn.add_css_class('flat')
      images_btn.signal_connect('clicked') { show_images_dialog }
      center.append(images_btn)

      location_btn = Gtk::Button.new
      location_btn.icon_name = 'mark-location-symbolic'
      location_btn.tooltip_text = 'Set Location'
      location_btn.add_css_class('flat')
      location_btn.signal_connect('clicked') { show_location_dialog }
      center.append(location_btn)

      toolbar.center_widget = center

      # Save button
      @save_button = Gtk::Button.new(label: 'Save')
      @save_button.add_css_class('suggested-action')
      @save_button.signal_connect('clicked') { on_save_clicked }
      toolbar.end_widget = @save_button

      # Editor column
      editor_column = Gtk::Box.new(:vertical, 8)
      editor_column.vexpand = true
      editor_column.hexpand = true
      editor_column.margin_start = 18
      editor_column.margin_end = 18
      editor_column.margin_bottom = 18
      append(editor_column)

      # Indicators
      @indicators_box = Gtk::Box.new(:horizontal, 12)
      @indicators_box.margin_bottom = 8
      @indicators_box.add_css_class('entry-indicators')

      @tags_indicator = Gtk::Label.new('')
      @tags_indicator.halign = :start
      @tags_indicator.add_css_class('indicator-label')
      @indicators_box.append(@tags_indicator)

      @location_indicator = Gtk::Label.new('')
      @location_indicator.halign = :start
      @location_indicator.add_css_class('indicator-label')
      @indicators_box.append(@location_indicator)

      @images_indicator = Gtk::Label.new('')
      @images_indicator.halign = :start
      @images_indicator.add_css_class('indicator-label')
      @indicators_box.append(@images_indicator)

      editor_column.append(@indicators_box)

      # Title entry
      @title_entry = Gtk::Entry.new
      @title_entry.placeholder_text = 'Entry Title'
      @title_entry.hexpand = true
      @title_entry.add_css_class('title-entry')
      @title_entry.signal_connect('changed') { mark_dirty }
      editor_column.append(@title_entry)

      # Content view
      scrolled = Gtk::ScrolledWindow.new
      scrolled.vexpand = true
      scrolled.hexpand = true
      scrolled.set_policy(:never, :automatic)

      @content_view = Gtk::TextView.new
      @content_view.wrap_mode = :word_char
      @content_view.left_margin = 8
      @content_view.right_margin = 8
      @content_view.top_margin = 8
      @content_view.bottom_margin = 8
      @content_view.vexpand = true
      @content_view.hexpand = true
      @content_view.set_size_request(400, -1)
      @content_view.add_css_class('text-view')
      @content_view.buffer.signal_connect('changed') { mark_dirty }

      scrolled.child = @content_view
      editor_column.append(scrolled)
    end

    def show_tags_dialog
      dialog = EntryTagsDialog.new(root, @data_manager, @selected_tag_uuids)
      dialog.signal_connect('response') do |dlg, response|
        if response == Gtk::ResponseType::ACCEPT
          @selected_tag_uuids = dlg.selected_tag_uuids.dup
          mark_dirty
          update_indicators
        end
        dlg.close
      end
      dialog.present
    end

    def show_images_dialog
      dialog = EntryImagesDialog.new(root, @image_paths)
      dialog.signal_connect('response') do |dlg, response|
        if response == Gtk::ResponseType::ACCEPT
          @image_paths = dlg.image_paths.dup
          mark_dirty
          update_indicators
        end
        dlg.close
      end
      dialog.present
    end

    def show_location_dialog
      dialog = EntryLocationDialog.new(root, @location_text)
      dialog.signal_connect('response') do |dlg, response|
        if response == Gtk::ResponseType::ACCEPT
          @location_text = dlg.location_text
          mark_dirty
          update_indicators
        end
        dlg.close
      end
      dialog.present
    end

    def update_indicators
      # Tags indicator
      if @selected_tag_uuids.any?
        tag_names = @data_manager.tags
                                 .select { |t| @selected_tag_uuids.include?(t.uuid) }
                                 .map(&:name)
        if tag_names.any?
          @tags_indicator.text = "🏷️ #{tag_names.join(', ')}"
          @tags_indicator.visible = true
        else
          @tags_indicator.visible = false
        end
      else
        @tags_indicator.visible = false
      end

      # Location indicator
      if @location_text && !@location_text.strip.empty?
        @location_indicator.text = "📍 #{@location_text}"
        @location_indicator.visible = true
      else
        @location_indicator.visible = false
      end

      # Images indicator
      if @image_paths.any?
        @images_indicator.text = "🖼️ #{@image_paths.length} image(s)"
        @images_indicator.visible = true
      else
        @images_indicator.visible = false
      end
    end

    def mark_dirty
      @dirty = true
      update_save_button_state
    end

    def reset_dirty
      @dirty = false
      update_save_button_state
    end

    def update_save_button_state
      has_text = !@title_entry.text.strip.empty? || !content_text.strip.empty?
      @save_button.sensitive = @dirty && has_text
    end

    def on_save_clicked
      title = @title_entry.text
      content = content_text

      if title.empty? && content.empty?
        signal_emit('cancelled')
        return
      end

      reset_dirty

      if @editing_entry.nil?
        signal_emit('saved', 0, true)
      else
        signal_emit('saved', @editing_entry.object_id, false)
      end
    end
  end
end
