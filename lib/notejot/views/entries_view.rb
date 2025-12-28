# frozen_string_literal: true

require 'gtk4'
require 'adwaita'

module Notejot
  # View displaying the list of entries
  class EntriesView < Gtk::Box
    type_register

    signal_new('entry-selected-for-edit', GLib::Signal::RUN_FIRST, nil, nil, GLib::Type['gpointer'])
    signal_new('entry-deleted', GLib::Signal::RUN_FIRST, nil, nil, GLib::Type['gpointer'])
    signal_new('entry-restored', GLib::Signal::RUN_FIRST, nil, nil, GLib::Type['gpointer'])
    signal_new('list-updated', GLib::Signal::RUN_FIRST, nil, nil, Integer, String)

    # Color mapping for tag chips
    COLOR_MAP = {
      '#e57373' => 'red',
      '#f06292' => 'pink',
      '#ba68c8' => 'purple',
      '#7986cb' => 'indigo',
      '#64b5f6' => 'blue',
      '#32ade6' => 'cyan',
      '#4dd0e1' => 'teal',
      '#4db6ac' => 'mint',
      '#81c784' => 'green',
      '#ffd54f' => 'yellow',
      '#ffb74d' => 'orange',
      '#bcaaa4' => 'brown'
    }.freeze

    def initialize(data_manager)
      super(orientation: :vertical, spacing: 0)

      @data_manager = data_manager
      @current_tag_uuid = nil

      hexpand = true
      add_css_class('main-content')

      setup_ui
    end

    def set_current_tag(uuid, display_name)
      @current_tag_uuid = uuid
      @header_label.text = display_name
      refresh_list
    end

    def refresh_list
      # Clear existing entries
      child = @entry_list_box.first_child
      while child
        next_child = child.next_sibling
        @entry_list_box.remove(child)
        child = next_child
      end

      entries = fetch_entries
      query = @search_entry&.text&.strip

      # Filter by search
      entries = filter_entries(entries, query) if query && !query.empty?

      signal_emit('list-updated', entries.length, query || '')

      return if entries.empty?

      # Group by date
      now = Time.now
      today = now.strftime('%Y-%m-%d')
      yesterday = (now - 86_400).strftime('%Y-%m-%d')
      last_date = nil

      entries.each do |entry|
        entry_date = entry.date.strftime('%Y-%m-%d')

        if last_date.nil? || last_date != entry_date
          date_label_text = case entry_date
                            when today then 'Today'
                            when yesterday then 'Yesterday'
                            else entry.date.strftime('%A, %B %d')
                            end

          date_label = Gtk::Label.new(date_label_text)
          date_label.halign = :start
          date_label.add_css_class('date-label')
          @entry_list_box.append(date_label)

          last_date = entry_date
        end

        card = create_entry_card(entry)
        @entry_list_box.append(card)
      end
    end

    private

    def setup_ui
      # Header bar
      header_bar = Adw::HeaderBar.new
      header_bar.show_start_title_buttons = false
      append(header_bar)

      # Header with title and search
      header_box = Gtk::Box.new(:horizontal, 0)
      header_box.margin_end = 18
      header_box.margin_bottom = 12
      append(header_box)

      @header_label = Gtk::Label.new('All Entries')
      @header_label.halign = :start
      @header_label.add_css_class('header')
      header_box.append(@header_label)

      spacer = Gtk::Box.new(:horizontal, 0)
      spacer.hexpand = true
      header_box.append(spacer)

      @search_entry = Gtk::SearchEntry.new
      @search_entry.placeholder_text = 'Search entries...'
      @search_entry.add_css_class('search')
      @search_entry.signal_connect('search-changed') do
        refresh_list
        @search_entry.grab_focus
      end
      header_box.append(@search_entry)

      # Entry list
      scrolled = Gtk::ScrolledWindow.new
      scrolled.set_policy(:never, :automatic)
      scrolled.vexpand = true
      append(scrolled)

      @entry_list_box = Gtk::ListBox.new
      @entry_list_box.selection_mode = :none
      @entry_list_box.add_css_class('entry-list')
      scrolled.child = @entry_list_box
    end

    def fetch_entries
      case @current_tag_uuid
      when 'deleted'
        @data_manager.get_entries(deleted_only: true)
      when 'pinned'
        @data_manager.get_pinned_entries
      when nil, '', 'all'
        @data_manager.get_entries
      else
        @data_manager.get_entries_for_tag(@current_tag_uuid)
      end
    end

    def filter_entries(entries, query)
      pattern = Regexp.new(Regexp.escape(query), Regexp::IGNORECASE)
      entries.select do |entry|
        pattern.match?(entry.title || '') || pattern.match?(entry.content || '')
      end.sort_by { |e| -e.creation_timestamp }
    end

    def create_entry_card(entry)
      box = Gtk::Box.new(:vertical, 5)
      box.add_css_class('entry-card')

      # Main content
      main_box = Gtk::Box.new(:horizontal, 10)
      main_box.hexpand = true
      box.append(main_box)

      text_box = Gtk::Box.new(:vertical, 10)
      text_box.hexpand = true
      main_box.append(text_box)

      # Title
      title = Gtk::Label.new(entry.title)
      title.xalign = 0
      title.wrap = true
      title.add_css_class('entry-header')
      text_box.append(title)

      # Date
      date = Gtk::Label.new(entry.date.strftime('%A, %B %d'))
      date.xalign = 0
      date.add_css_class('date')
      text_box.append(date)

      # Content preview
      lines = entry.content.split("\n").first(3).join("\n")
      content = Gtk::Label.new(lines)
      content.xalign = 0
      content.wrap = true
      content.hexpand = true
      content.add_css_class('content')
      text_box.append(content)

      # Tags
      if entry.tag_uuids.any?
        tags_row = Gtk::Box.new(:horizontal, 4)
        tags_row.halign = :start
        tags_row.margin_start = 18

        entry.tag_uuids.each do |tag_uuid|
          tag = @data_manager.tags.find { |t| t.uuid == tag_uuid }
          next unless tag

          chip = create_tag_chip(tag)
          tags_row.append(chip)
        end

        text_box.append(tags_row)
      end

      # Images
      if entry.image_paths.any?
        image_grid = create_image_grid(entry.image_paths.first(4))
        main_box.append(image_grid)
      end

      # Separator
      separator = Gtk::Separator.new(:horizontal)
      separator.margin_top = 12
      box.append(separator)

      # Actions
      actions_box = Gtk::Box.new(:horizontal, 12)
      actions_box.halign = :end
      actions_box.margin_end = 18
      actions_box.margin_top = 12
      box.append(actions_box)

      unless @current_tag_uuid == 'deleted'
        pin_button = Gtk::ToggleButton.new
        pin_button.add_css_class('entry-pin-button')
        pin_button.active = entry.is_pinned

        update_pin_button(pin_button)

        pin_button.signal_connect('toggled') do
          entry.is_pinned = pin_button.active?
          @data_manager.save_data
          update_pin_button(pin_button)
          refresh_list if @current_tag_uuid == 'pinned' && !entry.is_pinned
        end
        actions_box.append(pin_button)
      end

      # Menu button
      menu_button = create_menu_button(entry)
      actions_box.append(menu_button)

      row = Gtk::ListBoxRow.new
      row.child = box
      row
    end

    def create_tag_chip(tag)
      chip = Gtk::Box.new(:horizontal, 6)
      chip.add_css_class('tag-chip')
      chip.valign = :center

      if tag.color && !tag.color.empty?
        color_name = COLOR_MAP[tag.color] || ''
        chip.add_css_class("tag-chip-#{color_name}") unless color_name.empty?
      end

      if tag.icon_name && !tag.icon_name.empty?
        icon = Gtk::Image.new(icon_name: tag.icon_name, pixel_size: 14)
        chip.append(icon)
      end

      label = Gtk::Label.new(tag.name)
      chip.append(label)

      chip
    end

    def create_image_grid(paths)
      grid = Gtk::Grid.new
      grid.row_spacing = 6
      grid.column_spacing = 6
      grid.halign = :end
      grid.valign = :start
      grid.margin_end = 18

      paths.each_with_index do |path, i|
        next unless File.exist?(path)

        begin
          pixbuf = GdkPixbuf::Pixbuf.new(file: path, width: 64, height: 64, preserve_aspect_ratio: true)
          texture = Gdk::Texture.for_pixbuf(pixbuf)
          image = Gtk::Image.new
          image.set_from_paintable(texture)
          image.pixel_size = 64

          container = Gtk::Box.new(:vertical, 0)
          container.set_size_request(72, 72)
          container.add_css_class('entry-thumbnail')
          container.append(image)

          grid.attach(container, i % 2, i / 2, 1, 1)
        rescue StandardError
          next
        end
      end

      grid
    end

    def update_pin_button(button)
      if button.active?
        button.icon_name = 'user-bookmarks-filled-symbolic'
        button.tooltip_text = 'Remove Bookmark'
      else
        button.icon_name = 'user-bookmarks-symbolic'
        button.tooltip_text = 'Add Bookmark'
      end
    end

    def create_menu_button(entry)
      menu_button = Gtk::MenuButton.new
      menu_button.add_css_class('entry-menu-button')
      menu_button.child = Gtk::Image.new(icon_name: 'view-more-horizontal-symbolic')
      menu_button.halign = :end
      menu_button.valign = :center

      menu = Gio::Menu.new

      if @current_tag_uuid == 'deleted'
        menu.append('Restore', 'entry.restore')
        menu.append('Delete Permanently', 'entry.delete')
      else
        menu.append('Edit', 'entry.edit')
        menu.append('Delete', 'entry.delete')
      end

      menu_button.menu_model = menu

      # Action group
      action_group = Gio::SimpleActionGroup.new

      edit_action = Gio::SimpleAction.new('edit', nil)
      edit_action.signal_connect('activate') do
        signal_emit('entry-selected-for-edit', entry.object_id)
        # Store entry for retrieval
        @selected_entry = entry
      end
      action_group.add_action(edit_action)

      delete_action = Gio::SimpleAction.new('delete', nil)
      delete_action.signal_connect('activate') do
        signal_emit('entry-deleted', entry.object_id)
        @selected_entry = entry
      end
      action_group.add_action(delete_action)

      restore_action = Gio::SimpleAction.new('restore', nil)
      restore_action.signal_connect('activate') do
        signal_emit('entry-restored', entry.object_id)
        @selected_entry = entry
      end
      action_group.add_action(restore_action)

      menu_button.insert_action_group('entry', action_group)

      menu_button
    end
  end
end
