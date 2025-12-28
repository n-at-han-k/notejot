# frozen_string_literal: true

require 'gtk4'
require 'adwaita'

require_relative '../widgets/tag_row'
require_relative '../settings/settings_manager'
require_relative '../dialogs/add_tag_dialog'

module Notejot
  # Sidebar with tags, insights, and places cards
  class Sidebar < Gtk::Box
    type_register

    signal_new('tag-selected', GLib::Signal::RUN_FIRST, nil, nil, String, String)
    signal_new('add-tag-clicked', GLib::Signal::RUN_FIRST, nil, nil)
    signal_new('settings-clicked', GLib::Signal::RUN_FIRST, nil, nil)
    signal_new('view-switched', GLib::Signal::RUN_FIRST, nil, nil, String)

    def initialize(data_manager)
      super(orientation: :vertical, spacing: 0)

      @data_manager = data_manager
      @settings_manager = SettingsManager.instance
      @editing_mode = false

      set_size_request(325, -1)
      hexpand = false
      add_css_class('sidebar')

      setup_ui
    end

    def refresh_tags
      # Clear existing tags
      child = @tag_list_box.first_child
      while child
        next_child = child.next_sibling
        @tag_list_box.remove(child)
        child = next_child
      end

      # All Entries
      all_row = TagRow.new(
        color: nil,
        name: 'All Entries',
        count: @data_manager.get_entries.length.to_s,
        icon_name: 'user-home-symbolic',
        tag_uuid: 'all'
      )
      @tag_list_box.append(all_row)

      # Bookmarks
      pinned = @data_manager.get_pinned_entries
      if pinned.any?
        bookmarks_row = TagRow.new(
          color: nil,
          name: 'Bookmarks',
          count: pinned.length.to_s,
          icon_name: 'user-bookmarks-symbolic',
          tag_uuid: 'pinned'
        )
        @tag_list_box.append(bookmarks_row)
      end

      # User tags (sorted)
      sorted_tags = sort_tags(@data_manager.tags, @settings_manager.tag_order)
      sorted_tags.each do |tag|
        row = TagRow.new(
          color: tag.color,
          name: tag.name,
          count: @data_manager.get_entries_for_tag(tag.uuid).length.to_s,
          icon_name: tag.icon_name,
          tag_uuid: tag.uuid
        )

        row.signal_connect('deleted') do |_, uuid|
          @data_manager.delete_tag(uuid)
          @data_manager.save_data
          refresh_tags
        end

        row.signal_connect('edit-requested') do |_, uuid|
          edit_tag(uuid)
        end

        @tag_list_box.append(row)
        setup_tag_dnd(row)
      end

      # Recently Deleted
      deleted_row = TagRow.new(
        color: nil,
        name: 'Recently Deleted',
        count: @data_manager.get_entries(deleted_only: true).length.to_s,
        icon_name: 'user-trash-symbolic',
        tag_uuid: 'deleted'
      )
      @tag_list_box.append(deleted_row)

      @tag_list_box.select_row(@tag_list_box.row_at_index(0))
      update_edit_mode_ui
    end

    def update_stats
      entries = @data_manager.get_entries
      now = Time.now

      year_count = entries.count { |e| e.date.year == now.year }
      unique_days = entries.map { |e| e.date.strftime('%Y-%m-%d') }.uniq.count
      words_count = entries.sum do |e|
        e.content.split(/\s+/).reject(&:empty?).count
      end

      location_count = @data_manager.get_unique_locations.length

      @insights_year_label.text = year_count.to_s
      @insights_days_label.text = unique_days.to_s
      @insights_words_label.text = words_count.to_s
      @places_count_label.text = location_count.to_s
    end

    private

    def setup_ui
      # Header with app bar
      header_bar = Adw::HeaderBar.new
      header_bar.show_end_title_buttons = false
      append(header_bar)

      # Header buttons
      header_buttons = Gtk::Box.new(:horizontal, 6)
      header_buttons.halign = :end
      header_buttons.margin_end = 12
      header_buttons.margin_top = 4
      header_buttons.margin_bottom = 12
      append(header_buttons)

      # Edit button
      @edit_button = Gtk::Button.new
      @edit_button.icon_name = 'document-edit-symbolic'
      @edit_button.tooltip_text = 'Edit Sidebar'
      @edit_button.add_css_class('flat')
      @edit_button.signal_connect('clicked') { toggle_editing_mode }
      header_buttons.append(@edit_button)

      # Settings button
      settings_button = Gtk::Button.new
      settings_button.icon_name = 'open-menu-symbolic'
      settings_button.tooltip_text = 'Open Settings...'
      settings_button.add_css_class('flat')
      settings_button.signal_connect('clicked') { signal_emit('settings-clicked') }
      header_buttons.append(settings_button)

      # Insights card
      @insights_card = create_insights_card
      @insights_card.signal_connect('clicked') do
        signal_emit('view-switched', 'insights') unless @editing_mode
        @tag_list_box.unselect_all
      end
      append(@insights_card)

      # Places card
      @places_card = create_places_card
      @places_card.signal_connect('clicked') do
        signal_emit('view-switched', 'places') unless @editing_mode
        @tag_list_box.unselect_all
      end
      append(@places_card)

      # Tags header
      tags_header = Gtk::Box.new(:horizontal, 0)
      tags_header.add_css_class('tags-header')
      append(tags_header)

      tags_label = Gtk::Label.new('Tags')
      tags_label.hexpand = true
      tags_label.halign = :start
      tags_label.add_css_class('header')
      tags_header.append(tags_label)

      @add_tag_button = Gtk::Button.new
      @add_tag_button.icon_name = 'list-add-symbolic'
      @add_tag_button.tooltip_text = 'Add Tag...'
      @add_tag_button.add_css_class('flat')
      @add_tag_button.signal_connect('clicked') { signal_emit('add-tag-clicked') }
      tags_header.append(@add_tag_button)

      # Tag list
      scrolled = Gtk::ScrolledWindow.new
      scrolled.vexpand = true
      scrolled.set_policy(:never, :automatic)
      append(scrolled)

      @tag_list_box = Gtk::ListBox.new
      @tag_list_box.add_css_class('sidebar-list')
      @tag_list_box.selection_mode = :single
      @tag_list_box.signal_connect('row-selected') { |_, row| on_tag_selected(row) }
      scrolled.child = @tag_list_box

      # Apply visibility settings
      update_card_visibility
    end

    def create_insights_card
      button = Gtk::Button.new
      button.add_css_class('card')
      button.add_css_class('insights-card')

      root = Gtk::Box.new(:vertical, 6)
      root.halign = :start
      root.hexpand = true
      button.child = root

      title = Gtk::Label.new('Insights')
      title.add_css_class('title')
      title.xalign = 0
      root.append(title)

      content = Gtk::Box.new(:horizontal, 42)
      root.append(content)

      # Left column - entries this year
      left = Gtk::Box.new(:vertical, 2)
      left.halign = :start

      @insights_year_label = Gtk::Label.new('0')
      @insights_year_label.add_css_class('stat-value')
      @insights_year_label.xalign = 0
      left.append(@insights_year_label)

      left.append(create_stat_label('Entries'))
      left.append(create_stat_label('This Year'))
      content.append(left)

      # Right column - days and words
      right = Gtk::Box.new(:vertical, 6)
      right.halign = :start

      # Days journaled
      days_box = Gtk::Box.new(:vertical, 2)
      days_top = Gtk::Box.new(:horizontal, 6)
      days_top.append(Gtk::Image.new(icon_name: 'x-office-calendar-symbolic', pixel_size: 16))
      @insights_days_label = Gtk::Label.new('0')
      @insights_days_label.add_css_class('stat-value-small')
      @insights_days_label.xalign = 0
      days_top.append(@insights_days_label)
      days_box.append(days_top)
      days_box.append(create_stat_label('Days Journaled'))
      right.append(days_box)

      # Total words
      words_box = Gtk::Box.new(:vertical, 2)
      words_top = Gtk::Box.new(:horizontal, 6)
      words_top.append(Gtk::Image.new(icon_name: 'quote-symbolic', pixel_size: 16))
      @insights_words_label = Gtk::Label.new('0')
      @insights_words_label.add_css_class('stat-value-small')
      @insights_words_label.xalign = 0
      words_top.append(@insights_words_label)
      words_box.append(words_top)
      words_box.append(create_stat_label('Total Words'))
      right.append(words_box)

      content.append(right)

      button
    end

    def create_places_card
      button = Gtk::Button.new
      button.add_css_class('card')
      button.add_css_class('places-card')
      button.set_size_request(-1, 148)

      box = Gtk::Box.new(:vertical, 0)
      box.halign = :start
      box.set_size_request(165, -1)
      button.child = box

      title = Gtk::Label.new('Places')
      title.add_css_class('title')
      title.xalign = 0
      box.append(title)

      count_box = Gtk::Box.new(:horizontal, 4)
      count_box.append(Gtk::Image.new(icon_name: 'location-active-symbolic', pixel_size: 24))
      @places_count_label = Gtk::Label.new('0')
      @places_count_label.add_css_class('stat-value')
      @places_count_label.xalign = 0
      count_box.append(@places_count_label)
      box.append(count_box)

      button
    end

    def create_stat_label(text)
      label = Gtk::Label.new(text)
      label.add_css_class('stat-title')
      label.xalign = 0
      label
    end

    def on_tag_selected(row)
      return unless row.is_a?(TagRow)

      signal_emit('tag-selected', row.tag_uuid, row.name)
    end

    def sort_tags(tags, order)
      by_uuid = tags.to_h { |t| [t.uuid, t] }
      used = Set.new
      result = []

      order.each do |uuid|
        if by_uuid.key?(uuid)
          result << by_uuid[uuid]
          used << uuid
        end
      end

      tags.each do |t|
        result << t unless used.include?(t.uuid)
      end

      result
    end

    def setup_tag_dnd(row)
      return if row.tag_uuid.nil? || %w[deleted pinned all].include?(row.tag_uuid)

      # Drag source
      source = Gtk::DragSource.new
      source.actions = Gdk::DragAction::MOVE
      source.signal_connect('prepare') do |_, _x, _y|
        Gdk::ContentProvider.new_for_value(row.tag_uuid)
      end
      row.add_controller(source)

      # Drop target
      target = Gtk::DropTarget.new(GLib::Type['gchararray'], Gdk::DragAction::MOVE)
      target.signal_connect('drop') do |_, value, _x, y|
        next false unless @editing_mode

        handle_tag_drop(value.get_string, row, y)
      end
      row.add_controller(target)
    end

    def handle_tag_drop(dragged_uuid, target_row, y)
      return false if target_row.tag_uuid.nil? || dragged_uuid == target_row.tag_uuid

      # Determine insert position
      height = target_row.allocated_height
      insert_before = y < (height / 2.0)

      # Build current order
      sorted = sort_tags(@data_manager.tags, @settings_manager.tag_order)
      ordered_uuids = sorted.map(&:uuid)

      # Remove dragged
      without_dragged = ordered_uuids.reject { |u| u == dragged_uuid }

      # Find target index
      target_index = without_dragged.index(target_row.tag_uuid) || 0
      insert_index = insert_before ? target_index : target_index + 1

      # Insert at new position
      final_order = without_dragged.dup
      final_order.insert(insert_index, dragged_uuid)

      @settings_manager.tag_order = final_order
      refresh_tags
      true
    end

    def toggle_editing_mode
      @editing_mode = !@editing_mode
      update_edit_mode_ui
    end

    def update_edit_mode_ui
      @add_tag_button.sensitive = !@editing_mode

      # Update card visibility based on editing mode
      if @editing_mode
        @insights_card.visible = true
        @places_card.visible = true
      else
        update_card_visibility
      end

      # Update tag rows
      child = @tag_list_box.first_child
      while child
        child.editing = @editing_mode if child.is_a?(TagRow)
        child = child.next_sibling
      end
    end

    def update_card_visibility
      @insights_card.visible = @settings_manager.insights_card_enabled?
      @places_card.visible = @settings_manager.places_card_enabled?
    end

    def edit_tag(uuid)
      tag = @data_manager.tags.find { |t| t.uuid == uuid }
      return unless tag

      dialog = AddTagDialog.new(root, editing: true)
      dialog.name_text = tag.name
      dialog.selected_color = tag.color
      dialog.selected_icon_name = tag.icon_name

      dialog.signal_connect('response') do |dlg, response|
        if response == Gtk::ResponseType::ACCEPT
          new_name = dlg.name_text
          unless new_name.empty?
            tag.name = new_name
            tag.color = dlg.selected_color
            tag.icon_name = dlg.selected_icon_name
            @data_manager.save_data
            refresh_tags
            update_stats
          end
        end
        dlg.close
      end

      dialog.present
    end
  end
end
