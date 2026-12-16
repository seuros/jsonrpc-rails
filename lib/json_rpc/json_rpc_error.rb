# frozen_string_literal: true

require "concurrent/map"

module JSON_RPC
  # Custom exception class for JSON-RPC errors, based on the JSON-RPC 2.0 specification.
  class JsonRpcError < StandardError
    # Define the standard JSON-RPC 2.0 error codes
    ERROR_CODES = {
      parse_error: {
        code: -32_700,
        message: "Parse error"
      },
      invalid_request: {
        code: -32_600,
        message: "Invalid Request"
      },
      method_not_found: {
        code: -32_601,
        message: "Method not found"
      },
      invalid_params: {
        code: -32_602,
        message: "Invalid params"
      },
      internal_error: {
        code: -32_603,
        message: "Internal error"
      },
      # Implementation-defined server-errors -32000 to -32099
      server_error: {
        code: -32_000,
        message: "Server error"
      }
    }.freeze

    # Application error codes added with .register, by symbol
    @registered = Concurrent::Map.new
    @registration = Mutex.new

    # @return [Integer] The error code.
    # @return [Object] The error data.
    attr_reader :code, :data

    # Register an application error so it builds, renders and parses like a standard one.
    # Registering the same symbol and code again is a no-op, so reloaded code can repeat it.
    #
    # @param symbol [Symbol] The error symbol.
    # @param code [Integer] The error code.
    # @param message [String] The default message.
    # @raise [ArgumentError] if the symbol or code already names a different error.
    # @return [Hash] The registered error details.
    def self.register(symbol, code:, message:)
      raise ArgumentError, "Error symbol must be a Symbol" unless symbol.is_a?(Symbol)
      raise ArgumentError, "Error code must be an Integer" unless code.is_a?(Integer)

      details = { code: code, message: message.to_s.dup.freeze }.freeze
      @registration.synchronize do
        existing = ERROR_CODES[symbol] || @registered[symbol]
        return existing if existing && existing[:code] == code
        raise ArgumentError, "Error symbol #{symbol} is already #{existing[:code]}" if existing

        taken = all_codes.find { |_, other| other[:code] == code }
        raise ArgumentError, "Error code #{code} is already #{taken.first}" if taken

        @registered[symbol] = details
      end
    end

    # Retrieve error details by symbol.
    #
    # @param symbol [Symbol] The error symbol.
    # @raise [ArgumentError] if the error code is unknown.
    # @return [Hash] The error details.
    def self.[](symbol)
      ERROR_CODES[symbol] || @registered[symbol] or raise ArgumentError, "Unknown error symbol: #{symbol}"
    end

    # Retrieve error details by code.
    #
    # @param code [Integer] The error code.
    # @return [Hash, nil] The error details hash if found, otherwise nil.
    def self.find_by_code(code)
      all_codes.each_value.find { |details| details[:code] == code }
    end

    # Standard and registered errors, by symbol.
    #
    # @return [Hash{Symbol => Hash}]
    def self.all_codes
      ERROR_CODES.merge(@registered.each_pair.to_h)
    end

    # Build an error hash, allowing custom message or data to override defaults.
    #
    # @param symbol [Symbol] The error symbol.
    # @param message [String, nil] Optional custom message.
    # @param data [Object, nil] Optional custom data.
    # @return [Hash] The error hash.
    def self.build(symbol, message: nil, data: nil)
      error = self[symbol].dup
      error[:message] = message if message
      error[:data] = data if data
      error
    end

    # Initialize the error using a symbol key, with optional custom message and data.
    #
    # @param symbol [Symbol] The error symbol.
    # @param message [String, nil] Optional custom message.
    # @param data [Object, nil] Optional custom data.
    def initialize(symbol, message: nil, data: nil)
      error_details = self.class.build(symbol, message: message, data: data)
      @code = error_details[:code]
      @data = error_details[:data]
      super(error_details[:message])
    end

    # Returns a hash formatted for a JSON-RPC error response object (the value of the 'error' key).
    #
    # @return [Hash] The error hash.
    def to_h
      hash = { code: code, message: message }
      hash[:data] = data if data
      hash
    end

    # For ActiveSupport::JSON
    def as_json(*) = to_h
  end
end
