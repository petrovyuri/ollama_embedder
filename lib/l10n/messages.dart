/// Messages class (English only)
class Messages {
  // Factory method
  factory Messages.fromSystemLocale() {
    return Messages();
  }
  Messages();

  // General messages
  String get version => 'Version';
  String get help => 'Show help';
  String get verbose => 'Show detailed information';
  String get nonInteractive => 'Non-interactive mode (use default values)';
  String get inputPath => 'Input file or directory to process (required)';
  String get outputPath => 'Output directory for embeddings';
  String get urlOption => 'Ollama server URL';
  String get modelOption => 'Ollama model for embeddings';
  String get timeoutOption => 'Request timeout in milliseconds';

  // CLI messages
  String get cliTitle =>
      'emdeddings - CLI tool for creating embeddings from files';

  String get usage => 'Usage:';
  String get options => 'Options:';
  String get examples => 'Examples:';

  String get interactiveMode => 'Interactive mode';
  String get processSingleFile => 'Process single file';
  String get nonInteractiveMode => 'Non-interactive mode with parameters';

  // Checks
  String get checkingOllama => '🔍 Checking Ollama installation...';
  String get ollamaInstalled => '✅ Ollama is installed\n';
  String get ollamaNotInstalled =>
      '⚠️  Ollama is not installed or not found in PATH';

  String get ollamaInstallInstructions =>
      'To use this CLI, you need to install Ollama:';

  String get downloadAndInstall => '📥 Download and install: https://ollama.ai';

  String get afterInstall => 'After installation:';
  String get startOllama => '  1. Start Ollama: ollama serve';
  String get pullModel => '  2. Pull model: ollama pull mxbai-embed-large';
  String get detailedInstructions =>
      'Detailed instructions: https://ollama.ai/download';

  String get checkingServer => '🔍 Checking Ollama server availability';

  String get serverAvailable => '✅ Ollama server is available\n';

  String get serverUnavailable => '⚠️  Ollama server is unavailable at';

  String get ensureOllamaRunning => 'Make sure Ollama is running:';

  String get checkUrl => 'Or check the URL in config.yaml';

  String get checkingModel => '🔍 Checking if model is available...';
  String get modelAvailable => '✅ Model is available\n';
  String get modelNotAvailable => '⚠️  Model is not available';
  String get pullModelCommand => 'To download the model, run:';

  // Interactive mode
  String get interactiveModeTitle =>
      '🚀 Interactive embeddings creation mode\n';

  String get enterInputPath =>
      '📁 Enter path to folder or file to process (Enter for source): ';

  String get pathCannotBeEmpty => '❌ Error: Path cannot be empty';

  String get pathNotFound =>
      '❌ Error: Path not found (neither file nor directory):';

  String get enterOutputPath =>
      '📂 Enter path to save embeddings (Enter for source): ';

  // Settings
  String get settings => '📋 Settings:';
  String get settingsLoadedFromConfig => '📋 Settings loaded from config.yaml';
  String get inputFile => '   📄 Input file:';
  String get inputDirectory => '   📁 Input directory:';
  String get outputDirectory => '   📂 Output directory:';
  String get defaultOutputFolder => 'source';
  String get provider => '   🤖 Provider: Ollama';
  String get url => '   🌐 URL:';
  String get model => '   📦 Model:';

  // Processing
  String get startingProcessing => '🚀 Starting processing...\n';
  String get processingComplete => '✅ Processing complete!';
  String get processedFiles => '   Processed files:';
  String get errors => '   Errors:';
  String get errorList => '⚠️  Errors:';
  String get criticalError => '❌ Critical error:';

  // Errors
  String get nonInteractiveInputRequired =>
      '❌ Error: --input is required in non-interactive mode';

  String get pathNotFileOrDirectory =>
      '❌ Error: Path is neither a file nor a directory:';

  String ollamaConnectionFailed(String ollamaUrl) =>
      'Failed to connect to Ollama at $ollamaUrl. Make sure Ollama is running: ollama serve';

  String get configFileCreated =>
      '✅ config.yaml file created with default settings';

  String get configNote =>
      '  # Note: Ollama settings (URL and model) are loaded from config.yaml\n'
      '  # On first run, config.yaml will be created automatically';

  String get languageCode => 'en';
}
