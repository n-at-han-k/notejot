# frozen_string_literal: true

require 'gtk4'
require 'adwaita'

require_relative 'models/data_manager'
require_relative 'views/sidebar'
require_relative 'views/entries_view'
require_relative 'views/empty_state_view'
require_relative 'views/deleted_empty_state_view'
require_relative 'views/entry_editor_view'
require_relative 'views/insights_view'
require_relative 'views/places_view'
require_relative 'settings/settings_window'
require_relative 'dialogs/add_tag_dialog'

module Notejot
  # Main application window
  class Window < Adw::ApplicationWindow
    def initialize(app)
      super(application: app, title: 'Notejot')

      @data_manager = DataManager.new
      @current_tag_uuid = nil
      @selected_entry = nil
      @entry_editor_view = nil
      @settings_window = nil

      set_default_size(1024, 800)
      setup_ui
      setup_actions
      refresh_sidebar_tags
      update_stats

      present
    end

    def open_new_entry
      return if @current_tag_uuid == 'deleted'

      open_entry_editor(nil)
    end

    private

    def setup_ui
      main_box = Gtk::Box.new(:horizontal, 0)
      set_content(main_box)

      # Sidebar
      @sidebar = Sidebar.new(@data_manager)
      @sidebar.signal_connect('tag-selected') { |_, uuid, name| on_tag_selected(uuid, name) }
      @sidebar.signal_connect('add-tag-clicked') { on_add_tag_clicked }
      @sidebar.signal_connect('settings-clicked') { on_settings_clicked }
      @sidebar.signal_connect('view-switched') { |_, view_name| switch_to_view(view_name) }
      main_box.append(@sidebar)

      # Main content container
      @main_content_container = Gtk::Box.new(:vertical, 0)
      @main_content_container.hexpand = true
      main_box.append(@main_content_container)

      # Views
      @entries_view = EntriesView.new(@data_manager)
      @entries_view.signal_connect('entry-selected-for-edit') { |_, entry| on_entry_selected_for_edit(entry) }
      @entries_view.signal_connect('entry-deleted') { |_, entry| on_entry_deleted(entry) }
      @entries_view.signal_connect('entry-restored') { |_, entry| on_entry_restored(entry) }
      @entries_view.signal_connect('list-updated') { |_, count, query| on_list_updated(count, query) }

      @empty_state_view = EmptyStateView.new
      @empty_state_view.signal_connect('add-entry-clicked') { on_add_entry_clicked }

      @deleted_empty_state_view = DeletedEmptyStateView.new
      @insights_view = InsightsView.new(@data_manager)
      @places_view = PlacesView.new(@data_manager)

      # FAB overlay for entries view
      @fab_overlay = Gtk::Overlay.new
      @fab_overlay.child = @entries_view

      fab = Gtk::Button.new
      fab.icon_name = 'list-add-symbolic'
      fab.add_css_class('suggested-action')
      fab.add_css_class('circular')
      fab.add_css_class('fab')
      fab.halign = :center
      fab.valign = :end
      fab.margin_bottom = 24
      fab.signal_connect('clicked') { on_add_entry_clicked }
      @fab_overlay.add_overlay(fab)

      @main_content_container.append(@fab_overlay)
    end

    def setup_actions
      action_group = Gio::SimpleActionGroup.new

      edit_action = Gio::SimpleAction.new('edit-entry', nil)
      edit_action.signal_connect('activate') { on_edit_entry_clicked }
      action_group.add_action(edit_action)

      delete_action = Gio::SimpleAction.new('delete-entry', nil)
      delete_action.signal_connect('activate') { on_delete_entry_clicked }
      action_group.add_action(delete_action)

      restore_action = Gio::SimpleAction.new('restore-entry', nil)
      restore_action.signal_connect('activate') { on_restore_entry_clicked }
      action_group.add_action(restore_action)

      sync_action = Gio::SimpleAction.new('sync-now', nil)
      sync_action.signal_connect('activate') { on_sync_now_clicked }
      action_group.add_action(sync_action)

      insert_action_group('win', action_group)
    end

    def switch_to_view(view_name)
      # Check for unsaved changes in editor
      if view_name != 'editor' && @entry_editor_view &&
         @main_content_container.first_child == @entry_editor_view &&
         @entry_editor_view.dirty?
        show_discard_dialog(view_name)
        return
      end

      perform_view_switch(view_name)
    end

    def perform_view_switch(view_name)
      current_child = @main_content_container.first_child
      @main_content_container.remove(current_child) if current_child

      case view_name
      when 'entries'
        @main_content_container.append(@fab_overlay)
      when 'empty'
        @main_content_container.append(@empty_state_view)
      when 'deleted-empty'
        @main_content_container.append(@deleted_empty_state_view)
      when 'editor'
        @main_content_container.append(@entry_editor_view) if @entry_editor_view
      when 'insights'
        @main_content_container.append(@insights_view)
      when 'places'
        @main_content_container.append(@places_view)
      end
    end

    def show_discard_dialog(target_view)
      dialog = Adw::MessageDialog.new(self, 'Discard Unsaved Changes?',
                                      'You have unsaved changes. Discard them?')
      dialog.add_response('cancel', 'Cancel')
      dialog.add_response('discard', 'Discard')
      dialog.set_response_appearance('discard', :destructive)
      dialog.default_response = 'cancel'

      dialog.signal_connect('response') do |_, response|
        if response == 'discard'
          @entry_editor_view&.clear_dirty
          perform_view_switch(target_view)
        end
        dialog.close
      end

      dialog.present
    end

    def refresh_sidebar_tags
      @sidebar.refresh_tags
    end

    def on_tag_selected(tag_uuid, display_name)
      @current_tag_uuid = tag_uuid
      @entries_view.set_current_tag(tag_uuid, display_name)
      @empty_state_view.set_header_label(display_name)
      @deleted_empty_state_view.set_header_label(display_name)
      refresh_entry_list
    end

    def refresh_entry_list
      @entries_view.refresh_list
    end

    def update_stats
      @sidebar.update_stats
      @insights_view.update_view
      @places_view&.refresh_pins
    end

    def open_entry_editor(entry)
      @entry_editor_view ||= EntryEditorView.new(@data_manager)
      @entry_editor_view.signal_connect('saved') { |_, existing, is_new| on_editor_saved(existing, is_new) }
      @entry_editor_view.signal_connect('cancelled') { refresh_entry_list }

      @entry_editor_view.load_entry(entry)
      if entry.nil? && @current_tag_uuid && @current_tag_uuid != 'deleted'
        @entry_editor_view.preselect_tag(@current_tag_uuid)
      end
      switch_to_view('editor')
    end

    def on_editor_saved(existing, is_new)
      return unless @entry_editor_view

      title = @entry_editor_view.title_text
      content = @entry_editor_view.content_text
      address = @entry_editor_view.location_text
      tag_uuids = @entry_editor_view.selected_tag_uuids.dup

      if @current_tag_uuid && @current_tag_uuid != 'deleted'
        tag_uuids << @current_tag_uuid unless tag_uuids.include?(@current_tag_uuid)
      end

      if is_new
        new_entry = Entry.new(
          title: title,
          content: content,
          tag_uuids: tag_uuids
        )
        new_entry.location_address = address
        @entry_editor_view.image_paths.each { |p| new_entry.image_paths << p }
        save_entry_with_geocode(new_entry, true)
      elsif existing
        existing.title = title
        existing.content = content
        existing.tag_uuids = tag_uuids.dup
        existing.location_address = address
        existing.modified_timestamp = Time.now.utc.to_i
        existing.image_paths = @entry_editor_view.image_paths.dup
        save_entry_with_geocode(existing, false)
      end

      refresh_entry_list
      @entry_editor_view&.clear_dirty
    end

    def save_entry_with_geocode(entry, is_new)
      Thread.new do
        entry.geocode_location
        GLib::Idle.add do
          save_entry_and_refresh(entry, is_new)
          GLib::SOURCE_REMOVE
        end
      end
    end

    def save_entry_and_refresh(entry, is_new)
      @data_manager.add_entry(entry) if is_new
      @data_manager.save_data
      refresh_sidebar_tags
      refresh_entry_list
      update_stats
    end

    def on_add_tag_clicked
      dialog = AddTagDialog.new(self, editing: false)
      dialog.signal_connect('response') do |dlg, response|
        if response == Gtk::ResponseType::ACCEPT
          name = dlg.name_text
          unless name.empty?
            tag = Tag.new(
              name: name,
              color: dlg.selected_color,
              icon_name: dlg.selected_icon_name
            )
            @data_manager.add_tag(tag)
            @data_manager.save_data
            refresh_sidebar_tags
          end
        end
        dlg.close
      end
      dialog.present
    end

    def on_settings_clicked
      @settings_window ||= SettingsWindow.new(self, @data_manager)
      @settings_window.signal_connect('close-request') do
        @settings_window = nil
        false
      end
      @settings_window.present
    end

    def on_entry_selected_for_edit(entry)
      @selected_entry = entry
      on_edit_entry_clicked
    end

    def on_entry_deleted(entry)
      @selected_entry = entry
      on_delete_entry_clicked
    end

    def on_entry_restored(entry)
      @selected_entry = entry
      on_restore_entry_clicked
    end

    def on_list_updated(count, query)
      if count.zero?
        if @current_tag_uuid == 'deleted'
          switch_to_view('deleted-empty')
        elsif query.nil? || query.empty?
          switch_to_view('empty')
        end
      else
        switch_to_view('entries')
      end
    end

    def on_edit_entry_clicked
      return unless @selected_entry

      open_entry_editor(@selected_entry)
    end

    def on_delete_entry_clicked
      return unless @selected_entry

      if @current_tag_uuid == 'deleted'
        show_permanent_delete_dialog(@selected_entry)
      else
        @data_manager.delete_entry(@selected_entry)
        @data_manager.save_data
        refresh_sidebar_tags
        refresh_entry_list
        update_stats
      end
    end

    def show_permanent_delete_dialog(entry)
      dialog = Adw::MessageDialog.new(self, 'Permanently Delete This Entry?',
                                      'Deleting this entry from trash will permanently remove it from Notejot.')
      dialog.add_response('cancel', 'Cancel')
      dialog.add_response('delete', 'Delete')
      dialog.set_response_appearance('delete', :destructive)
      dialog.default_response = 'cancel'

      dialog.signal_connect('response') do |_, response|
        if response == 'delete'
          @data_manager.permanently_delete_entry(entry)
          @data_manager.save_data
          refresh_sidebar_tags
          refresh_entry_list
          update_stats
        end
        dialog.close
      end

      dialog.present
    end

    def on_restore_entry_clicked
      return unless @selected_entry

      @data_manager.restore_entry(@selected_entry)
      @data_manager.save_data
      refresh_sidebar_tags
      refresh_entry_list
      update_stats
    end

    def on_sync_now_clicked
      @data_manager.sync_push
      refresh_sidebar_tags
      refresh_entry_list
      update_stats
    end

    def on_add_entry_clicked
      open_new_entry
    end
  end
end
