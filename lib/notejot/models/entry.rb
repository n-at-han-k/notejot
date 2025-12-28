# frozen_string_literal: true

require 'securerandom'
require 'json'
require 'net/http'
require 'uri'
require 'fileutils'

module Notejot
  # Entry model representing a note/journal entry
  class Entry
    attr_accessor :uuid, :title, :content, :creation_timestamp, :modified_timestamp,
                  :tag_uuids, :location_address, :latitude, :longitude,
                  :image_paths, :is_deleted, :is_pinned

    def initialize(title:, content:, tag_uuids: [], image_paths: nil, uuid: nil,
                   creation_timestamp: nil, modified_timestamp: nil,
                   location_address: nil, latitude: nil, longitude: nil,
                   is_deleted: false, is_pinned: false)
      now = Time.now.utc.to_i

      @uuid = uuid || SecureRandom.uuid
      @title = title
      @content = content
      @creation_timestamp = creation_timestamp || now
      @modified_timestamp = modified_timestamp || now
      @tag_uuids = tag_uuids.dup
      @location_address = location_address
      @latitude = latitude
      @longitude = longitude
      @is_deleted = is_deleted
      @is_pinned = is_pinned

      # Normalize and import images into app media dir
      @image_paths = []
      import_images(image_paths) if image_paths
    end

    def date
      Time.at(@creation_timestamp).localtime
    end

    # Serialize to hash for JSON
    def to_h
      h = {
        'uuid' => @uuid,
        'title' => @title,
        'content' => @content,
        'creation_timestamp' => @creation_timestamp,
        'modified_timestamp' => @modified_timestamp,
        'tag_uuids' => @tag_uuids,
        'is_deleted' => @is_deleted,
        'is_pinned' => @is_pinned
      }
      h['location_address'] = @location_address if @location_address
      h['latitude'] = @latitude if @latitude
      h['longitude'] = @longitude if @longitude

      # Store relative paths for portability
      h['image_paths'] = @image_paths.map do |path|
        if path.start_with?(media_dir)
          File.join('media', File.basename(path))
        else
          path
        end
      end

      h
    end

    def to_json(*args)
      to_h.to_json(*args)
    end

    # Deserialize from hash
    def self.from_h(hash)
      image_paths = (hash['image_paths'] || []).map do |path|
        next path if path.nil? || path.strip.empty?

        if path.start_with?('/')
          path
        elsif path.start_with?('media/')
          File.join(app_dir, path)
        else
          File.join(media_dir, path)
        end
      end.compact

      new(
        uuid: hash['uuid'],
        title: hash['title'],
        content: hash['content'],
        creation_timestamp: hash['creation_timestamp'],
        modified_timestamp: hash['modified_timestamp'],
        tag_uuids: hash['tag_uuids'] || [],
        location_address: hash['location_address'],
        latitude: hash['latitude'],
        longitude: hash['longitude'],
        image_paths: image_paths,
        is_deleted: hash['is_deleted'] || false,
        is_pinned: hash['is_pinned'] || false
      )
    end

    def self.from_json(json_string)
      from_h(JSON.parse(json_string))
    end

    # Geocode the location address using Nominatim
    def geocode_location
      return if @location_address.nil? || @location_address.strip.empty?

      begin
        encoded = URI.encode_www_form_component(@location_address)
        uri = URI("https://nominatim.openstreetmap.org/search?format=json&limit=1&q=#{encoded}")

        request = Net::HTTP::Get.new(uri)
        request['User-Agent'] = 'Notejot/1.0'

        response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) do |http|
          http.request(request)
        end

        if response.is_a?(Net::HTTPSuccess)
          results = JSON.parse(response.body)
          if results.any?
            @latitude = results[0]['lat'].to_f
            @longitude = results[0]['lon'].to_f
          end
        end
      rescue StandardError => e
        warn "Geocoding failed for '#{@location_address}': #{e.message}"
      end
    end

    private

    def import_images(paths)
      FileUtils.mkdir_p(media_dir)

      paths.each do |path|
        next if path.nil? || path.strip.empty?

        begin
          file_base = File.basename(path)
          dest = File.join(media_dir, "#{@uuid}_#{file_base}")

          unless File.exist?(dest)
            FileUtils.cp(path, dest) if File.exist?(path)
          end

          @image_paths << dest
        rescue StandardError => e
          warn "Failed to import image '#{path}': #{e.message}"
          @image_paths << path
        end
      end
    end

    def self.app_dir
      data_dir = ENV['XDG_DATA_HOME'] || File.join(Dir.home, '.local', 'share')
      File.join(data_dir, 'io.github.lainsce.Notejot')
    end

    def self.media_dir
      File.join(app_dir, 'media')
    end

    def app_dir
      self.class.app_dir
    end

    def media_dir
      self.class.media_dir
    end
  end
end
