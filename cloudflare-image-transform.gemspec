require_relative 'lib/cloudflare/image/transform/version'

Gem::Specification.new do |spec|
  spec.name = 'cloudflare-image-transform'
  spec.version = Cloudflare::Image::Transform::VERSION
  spec.authors = ['Vadim Kononov']
  spec.email = ['vadim@konoson.com']

  spec.summary = 'Build Cloudflare Image Transformations URLs and responsive srcsets in Ruby'
  spec.description = 'Resize, crop and convert images at the Cloudflare edge from plain Ruby. ' \
                     'Builds Image Transformations URLs and responsive srcsets, serves the best format by default, ' \
                     'and supports presets and absolute URLs. No framework required.'
  spec.homepage = 'https://github.com/vkononov/cloudflare-image-transform'
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 2.6.0'

  spec.metadata['homepage_uri'] = spec.homepage
  spec.metadata['source_code_uri'] = spec.homepage
  spec.metadata['changelog_uri'] = "#{spec.homepage}/releases"
  spec.metadata['rubygems_mfa_required'] = 'true'

  # Ship only what the gem needs at runtime: the library code plus the license
  # and readme. Using an allowlist keeps tests, tooling, and CI config out of
  # the package even as new development files are added over time.
  root_files = %w[LICENSE.txt README.md]
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).select do |f|
      f.start_with?('lib/') || root_files.include?(f)
    end
  end
  spec.require_paths = ['lib']
end
