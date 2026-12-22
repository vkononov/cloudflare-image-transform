require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class DefaultOptionsTest < Minitest::Test
        def test_images_are_served_in_the_best_format_the_browser_supports_by_default
          assert_equal '/cdn-cgi/image/format=auto/uploads/photo.jpg', Transformer.new.url('/uploads/photo.jpg')
        end

        def test_default_options_are_added_to_the_automatic_format
          assert_equal '/cdn-cgi/image/format=auto,quality=80/a.jpg',
                       Transformer.new(default_options: {quality: 80}).url('/a.jpg')
          assert_equal '/cdn-cgi/image/format=webp/a.jpg',
                       Transformer.new(default_options: {format: :webp}).url('/a.jpg')
        end

        def test_the_automatic_format_can_be_removed_with_nil
          assert_equal '/cdn-cgi/image/quality=80/a.jpg',
                       Transformer.new(default_options: {format: nil, quality: 80}).url('/a.jpg')

          configuration = Configuration.new
          configuration.default_options = {format: nil, quality: 80}

          assert_equal({quality: 80}, configuration.default_options)
        end
      end
    end
  end
end
