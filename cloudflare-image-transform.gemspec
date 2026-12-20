require_relative 'lib/cloudflare/image/transform/version'

Gem::Specification.new do |spec|
  spec.name = 'cloudflare-image-transform'
  spec.version = Cloudflare::Image::Transform::VERSION
  spec.authors = ['Vadim Kononov']
  spec.email = ['vadim@konoson.com']
  spec.summary = 'Build and validate Cloudflare Image Transformations URLs in Ruby'
  spec.homepage = 'https://github.com/vkononov/cloudflare-image-transform'
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 2.6.0'

  spec.metadata['homepage_uri'] = spec.homepage
  spec.metadata['source_code_uri'] = "#{spec.homepage}/tree/main"
  spec.metadata['changelog_uri'] = "#{spec.homepage}/releases"
  spec.metadata['rubygems_mfa_required'] = 'true'

  root_files = %w[LICENSE.txt README.md]
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__) do |files|
    files.readlines("\x0", chomp: true).select do |path|
      path.start_with?('lib/') || root_files.include?(path)
    end
  end
  spec.require_paths = ['lib']
end
