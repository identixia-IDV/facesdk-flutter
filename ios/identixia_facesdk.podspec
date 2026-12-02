Pod::Spec.new do |s|
  s.name             = 'identixia_facesdk'
  s.version          = '1.3.0-beta.3'
  s.summary          = 'Identixia Face LX Flutter plugin (bindings only)'
  s.description      = <<-DESC
Flutter bindings for Identixia Face SDK. Natives come from published
facesdk-android (Maven) and facesdk-ios (SPM) — this pod is the channel bridge only.
                       DESC
  s.homepage         = 'https://github.com/identixia-IDV/facesdk-flutter'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = { 'Identixia' => 'contact@identixia.com' }
  s.source           = { :git => 'https://github.com/identixia-IDV/facesdk-flutter.git', :tag => "v#{s.version}" }
  s.source_files     = 'identixia_facesdk/Sources/identixia_facesdk/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '15.0'
  s.swift_version    = '5.9'
  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'CLANG_ALLOW_NON_MODULAR_INCLUDES_IN_FRAMEWORK_MODULES' => 'YES',
  }
  # IdentixiaFaceEngine is resolved via ios/identixia_facesdk/Package.swift
  # (facesdk-ios @ 1.3.0) when Flutter Swift Package Manager is enabled.
end
