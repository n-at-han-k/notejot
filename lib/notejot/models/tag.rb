# frozen_string_literal: true

require 'securerandom'
require 'json'

module Notejot
  # Tag model for organizing entries
  class Tag
    attr_accessor :uuid, :name, :color, :icon_name

    def initialize(name:, color:, icon_name: nil, uuid: nil)
      @uuid = uuid || SecureRandom.uuid
      @name = name
      @color = color
      @icon_name = icon_name
    end

    # Serialize to hash for JSON
    def to_h
      h = {
        'uuid' => @uuid,
        'name' => @name,
        'color' => @color
      }
      h['icon_name'] = @icon_name if @icon_name
      h
    end

    def to_json(*args)
      to_h.to_json(*args)
    end

    # Deserialize from hash
    def self.from_h(hash)
      new(
        uuid: hash['uuid'],
        name: hash['name'],
        color: hash['color'],
        icon_name: hash['icon_name']
      )
    end

    def self.from_json(json_string)
      from_h(JSON.parse(json_string))
    end
  end
end
