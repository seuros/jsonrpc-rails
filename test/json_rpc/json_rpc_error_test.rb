# frozen_string_literal: true

require "test_helper"

module JSON_RPC
  class JsonRpcErrorTest < ActiveSupport::TestCase
    setup { JsonRpcError.register(:rate_limited, code: -32_050, message: "Rate limited") }

    test "a registered error builds like a standard one" do
      error = JsonRpcError.new(:rate_limited, data: { limit: 10 })

      assert_equal({ code: -32_050, message: "Rate limited", data: { limit: 10 } }, error.to_h)
    end

    test "a registered error is found by code" do
      assert_equal({ code: -32_050, message: "Rate limited" }, JsonRpcError.find_by_code(-32_050))
    end

    test "a response accepts a registered symbol" do
      response = Response.new(id: 1, error: :rate_limited)

      assert_equal({ code: -32_050, message: "Rate limited" }, response.error)
    end

    test "registering the same symbol and code again is a no-op" do
      assert_equal(-32_050, JsonRpcError.register(:rate_limited, code: -32_050, message: "Rate limited")[:code])
    end

    test "a symbol keeps its code" do
      error = assert_raises(ArgumentError) { JsonRpcError.register(:rate_limited, code: -32_051, message: "x") }

      assert_match(/already -32050/, error.message)
    end

    test "a code keeps its symbol" do
      assert_raises(ArgumentError) { JsonRpcError.register(:out_of_quota, code: -32_050, message: "x") }
      assert_raises(ArgumentError) { JsonRpcError.register(:not_invalid, code: -32_602, message: "x") }
    end

    test "standard errors cannot be redefined" do
      assert_raises(ArgumentError) { JsonRpcError.register(:invalid_params, code: -32_099, message: "x") }
    end

    test "the registered message is a frozen copy" do
      message = +"Over budget"
      JsonRpcError.register(:over_budget, code: -32_061, message: message)
      message << "!"

      assert_equal "Over budget", JsonRpcError[:over_budget][:message]
      assert_predicate JsonRpcError[:over_budget][:message], :frozen?
    end

    test "unknown symbols still raise" do
      assert_raises(ArgumentError) { JsonRpcError.new(:never_registered) }
    end
  end
end
