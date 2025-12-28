# frozen_string_literal: true

require 'gtk4'
require 'adwaita'

require_relative 'settings_manager'

module Notejot
  # Settings window for configuring app preferences
  class SettingsWindow < Adw::PreferencesWindow
    def initialize(parent, data_manager)
      super(transient_for: parent, modal: true)

      @data_manager = data_manager
      @settings = SettingsManager.instance

      set_title('Settings')
      setup_ui
    end

    private

    def setup_ui
      # Reminders page
      reminders_page = Adw::PreferencesPage.new
      reminders_page.title = 'Reminders'
      reminders_page.icon_name = 'alarm-symbolic'
      add(reminders_page)

      # Streak reminders group
      streak_group = Adw::PreferencesGroup.new
      streak_group.title = 'Daily Streak'
      streak_group.description = 'Get reminded to write every day'
      reminders_page.add(streak_group)

      streak_row = Adw::ActionRow.new
      streak_row.title = 'Enable Daily Reminder'

      @streak_switch = Gtk::Switch.new
      @streak_switch.active = @settings.streak_enabled?
      @streak_switch.valign = :center
      @streak_switch.signal_connect('notify::active') do
        @settings.streak_enabled = @streak_switch.active?
      end
      streak_row.add_suffix(@streak_switch)
      streak_row.activatable_widget = @streak_switch
      streak_group.add(streak_row)

      streak_time_row = Adw::ActionRow.new
      streak_time_row.title = 'Reminder Time'

      @streak_time_entry = Gtk::Entry.new
      @streak_time_entry.text = @settings.streak_time
      @streak_time_entry.placeholder_text = 'HH:MM'
      @streak_time_entry.max_width_chars = 5
      @streak_time_entry.valign = :center
      @streak_time_entry.signal_connect('changed') do
        @settings.streak_time = @streak_time_entry.text
      end
      streak_time_row.add_suffix(@streak_time_entry)
      streak_group.add(streak_time_row)

      # Scheduled reminders group
      schedule_group = Adw::PreferencesGroup.new
      schedule_group.title = 'Scheduled Reminders'
      schedule_group.description = 'Get reminded on specific days'
      reminders_page.add(schedule_group)

      schedule_row = Adw::ActionRow.new
      schedule_row.title = 'Enable Scheduled Reminders'

      @schedule_switch = Gtk::Switch.new
      @schedule_switch.active = @settings.scheduling_enabled?
      @schedule_switch.valign = :center
      @schedule_switch.signal_connect('notify::active') do
        @settings.scheduling_enabled = @schedule_switch.active?
      end
      schedule_row.add_suffix(@schedule_switch)
      schedule_row.activatable_widget = @schedule_switch
      schedule_group.add(schedule_row)

      schedule_time_row = Adw::ActionRow.new
      schedule_time_row.title = 'Reminder Time'

      @schedule_time_entry = Gtk::Entry.new
      @schedule_time_entry.text = @settings.scheduling_time
      @schedule_time_entry.placeholder_text = 'HH:MM'
      @schedule_time_entry.max_width_chars = 5
      @schedule_time_entry.valign = :center
      @schedule_time_entry.signal_connect('changed') do
        @settings.scheduling_time = @schedule_time_entry.text
      end
      schedule_time_row.add_suffix(@schedule_time_entry)
      schedule_group.add(schedule_time_row)

      # Days selection
      days_row = Adw::ActionRow.new
      days_row.title = 'Days'
      days_row.subtitle = 'Select days for reminders'

      days_box = Gtk::Box.new(:horizontal, 4)
      days_box.valign = :center

      day_names = %w[Mon Tue Wed Thu Fri Sat Sun]
      @day_buttons = []

      day_names.each_with_index do |name, i|
        day_num = i + 1 # 1=Mon, 7=Sun
        btn = Gtk::ToggleButton.new(label: name[0])
        btn.add_css_class('circular')
        btn.tooltip_text = name
        btn.active = @settings.scheduling_days_of_week.include?(day_num)

        btn.signal_connect('toggled') do
          update_scheduled_days
        end

        @day_buttons << { button: btn, day: day_num }
        days_box.append(btn)
      end

      days_row.add_suffix(days_box)
      schedule_group.add(days_row)

      # Sync page
      sync_page = Adw::PreferencesPage.new
      sync_page.title = 'Sync'
      sync_page.icon_name = 'emblem-synchronizing-symbolic'
      add(sync_page)

      sync_group = Adw::PreferencesGroup.new
      sync_group.title = 'Folder Sync'
      sync_group.description = 'Sync your notes to a folder (e.g., Nextcloud)'
      sync_page.add(sync_group)

      sync_row = Adw::ActionRow.new
      sync_row.title = 'Enable Sync'

      @sync_switch = Gtk::Switch.new
      @sync_switch.active = @settings.sync_enabled?
      @sync_switch.valign = :center
      @sync_switch.signal_connect('notify::active') do
        @settings.sync_enabled = @sync_switch.active?
      end
      sync_row.add_suffix(@sync_switch)
      sync_row.activatable_widget = @sync_switch
      sync_group.add(sync_row)

      folder_row = Adw::ActionRow.new
      folder_row.title = 'Sync Folder'

      folder_box = Gtk::Box.new(:horizontal, 4)
      folder_box.valign = :center

      @folder_entry = Gtk::Entry.new
      @folder_entry.text = @settings.sync_folder_path
      @folder_entry.placeholder_text = 'Select folder...'
      @folder_entry.width_chars = 20
      @folder_entry.signal_connect('changed') do
        @settings.sync_folder_path = @folder_entry.text
      end
      folder_box.append(@folder_entry)

      browse_btn = Gtk::Button.new
      browse_btn.icon_name = 'folder-symbolic'
      browse_btn.add_css_class('flat')
      browse_btn.signal_connect('clicked') { show_folder_chooser }
      folder_box.append(browse_btn)

      folder_row.add_suffix(folder_box)
      sync_group.add(folder_row)

      # Manual sync button
      sync_now_row = Adw::ActionRow.new
      sync_now_row.title = 'Sync Now'
      sync_now_row.subtitle = 'Manually sync your notes'

      sync_btn = Gtk::Button.new(label: 'Sync')
      sync_btn.add_css_class('suggested-action')
      sync_btn.valign = :center
      sync_btn.signal_connect('clicked') do
        @data_manager.sync_pull
        @data_manager.sync_push
      end
      sync_now_row.add_suffix(sync_btn)
      sync_group.add(sync_now_row)

      # Appearance page
      appearance_page = Adw::PreferencesPage.new
      appearance_page.title = 'Appearance'
      appearance_page.icon_name = 'applications-graphics-symbolic'
      add(appearance_page)

      sidebar_group = Adw::PreferencesGroup.new
      sidebar_group.title = 'Sidebar'
      appearance_page.add(sidebar_group)

      insights_row = Adw::ActionRow.new
      insights_row.title = 'Show Insights Card'

      @insights_switch = Gtk::Switch.new
      @insights_switch.active = @settings.insights_card_enabled?
      @insights_switch.valign = :center
      @insights_switch.signal_connect('notify::active') do
        @settings.insights_card_enabled = @insights_switch.active?
      end
      insights_row.add_suffix(@insights_switch)
      insights_row.activatable_widget = @insights_switch
      sidebar_group.add(insights_row)

      places_row = Adw::ActionRow.new
      places_row.title = 'Show Places Card'

      @places_switch = Gtk::Switch.new
      @places_switch.active = @settings.places_card_enabled?
      @places_switch.valign = :center
      @places_switch.signal_connect('notify::active') do
        @settings.places_card_enabled = @places_switch.active?
      end
      places_row.add_suffix(@places_switch)
      places_row.activatable_widget = @places_switch
      sidebar_group.add(places_row)

      # About page
      about_page = Adw::PreferencesPage.new
      about_page.title = 'About'
      about_page.icon_name = 'help-about-symbolic'
      add(about_page)

      about_group = Adw::PreferencesGroup.new
      about_page.add(about_group)

      about_row = Adw::ActionRow.new
      about_row.title = 'Notejot'
      about_row.subtitle = 'Version 4.0.0 (Ruby Edition)'

      icon = Gtk::Image.new(icon_name: 'io.github.lainsce.Notejot', pixel_size: 48)
      about_row.add_prefix(icon)
      about_group.add(about_row)

      credits_row = Adw::ActionRow.new
      credits_row.title = 'Originally by Lains'
      credits_row.subtitle = 'Converted to Ruby'
      about_group.add(credits_row)
    end

    def update_scheduled_days
      days = @day_buttons.select { |d| d[:button].active? }.map { |d| d[:day] }
      @settings.scheduling_days = days
    end

    def show_folder_chooser
      dialog = Gtk::FileChooserDialog.new(
        title: 'Select Sync Folder',
        parent: self,
        action: :select_folder,
        buttons: [['Cancel', Gtk::ResponseType::CANCEL], ['Select', Gtk::ResponseType::ACCEPT]]
      )

      dialog.signal_connect('response') do |dlg, response|
        if response == Gtk::ResponseType::ACCEPT
          file = dlg.file
          @folder_entry.text = file.path if file
        end
        dlg.close
      end

      dialog.present
    end
  end
end
