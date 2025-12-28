# frozen_string_literal: true

require 'json'
require 'fileutils'
require_relative 'tag'
require_relative 'entry'
require_relative '../settings/settings_manager'

module Notejot
  # Manages data persistence for tags and entries
  class DataManager
    attr_reader :tags, :entries

    def initialize
      @tags = []
      @entries = []
      @callbacks = { changed: [] }

      setup_paths
      migrate_old_format unless File.exist?(migration_flag_path)
      sync_pull_if_enabled
      load_data
    end

    def on_changed(&block)
      @callbacks[:changed] << block
    end

    def add_tag(tag)
      @tags << tag
    end

    def add_entry(entry)
      @entries << entry
    end

    def delete_tag(uuid)
      tag = @tags.find { |t| t.uuid == uuid }
      return unless tag

      @tags.delete(tag)
      @entries.each { |e| e.tag_uuids.delete(uuid) }
    end

    def delete_entry(entry)
      entry.is_deleted = true
    end

    def permanently_delete_entry(entry)
      @entries.delete(entry)
    end

    def restore_entry(entry)
      entry.is_deleted = false
    end

    def get_entries(deleted_only: false)
      result = @entries.select { |e| e.is_deleted == deleted_only }
      result.sort_by { |e| -e.creation_timestamp }
    end

    def get_entries_for_tag(uuid)
      result = @entries.select do |e|
        !e.is_deleted && e.tag_uuids.include?(uuid)
      end
      result.sort_by { |e| -e.creation_timestamp }
    end

    def get_pinned_entries
      result = @entries.select { |e| e.is_pinned && !e.is_deleted }
      result.sort_by { |e| -e.creation_timestamp }
    end

    def get_unique_locations
      location_map = {}

      @entries.each do |entry|
        next if entry.is_deleted || entry.latitude.nil? || entry.longitude.nil?

        lat_rounded = (entry.latitude * 10_000).round / 10_000.0
        lon_rounded = (entry.longitude * 10_000).round / 10_000.0
        key = "#{lat_rounded},#{lon_rounded}"

        location_map[key] ||= entry
      end

      location_map.values
    end

    def save_data
      save_tags
      save_entries
      sync_push_if_enabled
      notify_changed
    end

    def sync_push
      sync_push_if_enabled
    end

    def sync_pull
      sync_pull_if_enabled
      load_data
    end

    def cleanup_media
      used_files = Set.new
      @entries.each do |entry|
        entry.image_paths.each do |path|
          used_files << File.basename(path) if path && !path.strip.empty?
        end
      end

      return unless Dir.exist?(@media_dir)

      Dir.foreach(@media_dir) do |name|
        next if ['.', '..'].include?(name)
        next if used_files.include?(name)

        File.delete(File.join(@media_dir, name))
      rescue StandardError
        # ignore deletion errors
      end
    end

    def load_data
      load_tags
      load_entries
    end

    private

    def setup_paths
      data_dir = ENV['XDG_DATA_HOME'] || File.join(Dir.home, '.local', 'share')
      @app_dir = File.join(data_dir, 'io.github.lainsce.Notejot')
      FileUtils.mkdir_p(@app_dir)

      @media_dir = File.join(@app_dir, 'media')
      FileUtils.mkdir_p(@media_dir)

      @tags_path = File.join(@app_dir, 'tags.json')
      @entries_path = File.join(@app_dir, 'entries.json')
    end

    def migration_flag_path
      File.join(@app_dir, '.notejot_migrated')
    end

    def save_tags
      data = @tags.map(&:to_h)
      File.write(@tags_path, JSON.pretty_generate(data))
    rescue StandardError => e
      warn "Failed to save tags: #{e.message}"
    end

    def save_entries
      data = @entries.map(&:to_h)
      File.write(@entries_path, JSON.pretty_generate(data))
    rescue StandardError => e
      warn "Failed to save entries: #{e.message}"
    end

    def load_tags
      return unless File.exist?(@tags_path)

      data = JSON.parse(File.read(@tags_path))
      @tags = data.map { |h| Tag.from_h(h) }
    rescue StandardError => e
      warn "Failed to load tags: #{e.message}"
    end

    def load_entries
      return unless File.exist?(@entries_path)

      data = JSON.parse(File.read(@entries_path))
      @entries = data.map { |h| Entry.from_h(h) }
    rescue StandardError => e
      warn "Failed to load entries: #{e.message}"
    end

    def sync_pull_if_enabled
      settings = SettingsManager.instance
      return unless settings.sync_enabled?

      sync_base = settings.sync_folder_path
      return if sync_base.nil? || sync_base.strip.empty?

      sync_dir = File.join(sync_base, 'Notejot')
      FileUtils.mkdir_p(sync_dir)

      remote_tags_path = File.join(sync_dir, 'tags.json')
      remote_entries_path = File.join(sync_dir, 'entries.json')
      remote_media_dir = File.join(sync_dir, 'media')
      FileUtils.mkdir_p(remote_media_dir)

      # Merge tags and entries from remote
      merge_json_files(@tags_path, remote_tags_path, :tags)
      merge_json_files(@entries_path, remote_entries_path, :entries)

      # Pull media files
      if Dir.exist?(remote_media_dir)
        Dir.foreach(remote_media_dir) do |name|
          next if ['.', '..'].include?(name)

          src = File.join(remote_media_dir, name)
          dst = File.join(@media_dir, name)
          FileUtils.cp(src, dst) unless File.exist?(dst)
        rescue StandardError
          # ignore copy errors
        end
      end
    rescue StandardError => e
      warn "Sync pull failed: #{e.message}"
    end

    def sync_push_if_enabled
      settings = SettingsManager.instance
      return unless settings.sync_enabled?

      sync_base = settings.sync_folder_path
      return if sync_base.nil? || sync_base.strip.empty?

      sync_dir = File.join(sync_base, 'Notejot')
      remote_media_dir = File.join(sync_dir, 'media')
      FileUtils.mkdir_p(sync_dir)
      FileUtils.mkdir_p(remote_media_dir)

      # Copy data files
      FileUtils.cp(@tags_path, File.join(sync_dir, 'tags.json')) if File.exist?(@tags_path)
      FileUtils.cp(@entries_path, File.join(sync_dir, 'entries.json')) if File.exist?(@entries_path)

      # Copy media files
      @entries.each do |entry|
        entry.image_paths.each do |path|
          next if path.nil? || path.strip.empty?
          next unless File.exist?(path)

          dst = File.join(remote_media_dir, File.basename(path))
          FileUtils.cp(path, dst)
        rescue StandardError
          # ignore copy errors
        end
      end
    rescue StandardError => e
      warn "Sync push failed: #{e.message}"
    end

    def merge_json_files(local_path, remote_path, type)
      local_data = File.exist?(local_path) ? JSON.parse(File.read(local_path)) : []
      remote_data = File.exist?(remote_path) ? JSON.parse(File.read(remote_path)) : []

      if type == :tags
        merged = merge_by_uuid(local_data, remote_data)
      else
        merged = merge_entries_by_uuid(local_data, remote_data)
      end

      File.write(local_path, JSON.pretty_generate(merged))
    rescue StandardError => e
      warn "Merge failed for #{type}: #{e.message}"
    end

    def merge_by_uuid(local, remote)
      by_uuid = {}
      local.each { |item| by_uuid[item['uuid']] = item }
      remote.each { |item| by_uuid[item['uuid']] = item } # Remote wins
      by_uuid.values
    end

    def merge_entries_by_uuid(local, remote)
      local_by_uuid = local.to_h { |item| [item['uuid'], item] }
      remote_by_uuid = remote.to_h { |item| [item['uuid'], item] }

      all_uuids = (local_by_uuid.keys + remote_by_uuid.keys).uniq

      all_uuids.map do |uuid|
        local_item = local_by_uuid[uuid]
        remote_item = remote_by_uuid[uuid]

        if local_item && remote_item
          # Pick the one with higher modified_timestamp
          if local_item['modified_timestamp'].to_i > remote_item['modified_timestamp'].to_i
            local_item
          else
            remote_item
          end
        else
          local_item || remote_item
        end
      end
    end

    def migrate_old_format
      notes_file = File.join(@app_dir, 'saved_notes.json')
      return unless File.exist?(notes_file)

      begin
        notebooks = JSON.parse(File.read(File.join(@app_dir, 'saved_notebooks.json')))
        notes = JSON.parse(File.read(notes_file))
        pinned = JSON.parse(File.read(File.join(@app_dir, 'saved_pinned_notes.json')))
        trash = JSON.parse(File.read(File.join(@app_dir, 'saved_trash.json')))

        tag_map = {}
        notebooks.each do |nb|
          tag = Tag.new(
            uuid: nb['id'],
            name: nb['title'],
            color: '#ffd54f'
          )
          add_tag(tag)
          tag_map[nb['title']] = tag.uuid
        end

        import_notes(notes, tag_map, deleted: false, pinned: false)
        import_notes(pinned, tag_map, deleted: false, pinned: true)
        import_notes(trash, tag_map, deleted: true, pinned: false)

        save_data

        File.write(migration_flag_path, 'done')

        # Rename old files
        %w[saved_notes saved_pinned_notes saved_notebooks saved_trash].each do |name|
          old_path = File.join(@app_dir, "#{name}.json")
          new_path = File.join(@app_dir, "#{name}_migrated.json")
          File.rename(old_path, new_path) if File.exist?(old_path)
        end
      rescue StandardError => e
        warn "Migration failed: #{e.message}"
      end
    end

    def import_notes(notes, tag_map, deleted:, pinned:)
      notes.each do |note|
        color_line = "[Color: #{note['color']}]"
        content = "#{color_line}\n#{note['text']}"

        tag_uuids = []
        if note['notebook']
          tag_uuid = tag_map[note['notebook']]
          tag_uuids << tag_uuid if tag_uuid
        end

        image_paths = []
        image_paths << note['picture'] if note['picture'] && !note['picture'].empty?

        timestamp = parse_subtitle_timestamp(note['subtitle'])

        entry = Entry.new(
          uuid: note['id'],
          title: note['title'],
          content: content,
          creation_timestamp: timestamp,
          modified_timestamp: timestamp,
          tag_uuids: tag_uuids,
          image_paths: image_paths,
          is_deleted: deleted,
          is_pinned: pinned
        )

        add_entry(entry)
      end
    end

    def parse_subtitle_timestamp(subtitle)
      return Time.now.utc.to_i unless subtitle

      parts = subtitle.split(',', 2)
      return Time.now.utc.to_i unless parts.length == 2

      trimmed = parts[1].strip
      date_time_parts = trimmed.split(' ')
      return Time.now.utc.to_i unless date_time_parts.length == 2

      md = date_time_parts[0].split('/')
      hm = date_time_parts[1].gsub("\u2236", ':').split(':')

      return Time.now.utc.to_i unless md.length == 2 && hm.length == 2

      month = md[0].to_i
      day = md[1].to_i
      hour = hm[0].to_i
      minute = hm[1].to_i
      year = Time.now.year

      Time.local(year, month, day, hour, minute).to_i
    rescue StandardError
      Time.now.utc.to_i
    end

    def notify_changed
      @callbacks[:changed].each(&:call)
    end
  end
end
