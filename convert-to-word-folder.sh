#!/bin/bash

# Check if input and output directories are provided as arguments
if [[ $# -ge 2 ]]; then
  INPUT_DIR=$1
  OUTPUT_DIR=$2
else
  # Prompt the user for input and output directories if not provided
  read -p "Enter the input directory (containing markdown files): " INPUT_DIR
  read -p "Enter the output directory (for the converted .docx files): " OUTPUT_DIR
fi

# Validate the input directory
if [[ ! -d "$INPUT_DIR" ]]; then
  echo "Error: Input directory '$INPUT_DIR' does not exist."
  exit 1
fi

# Create the output directory if it doesn't exist
if [[ ! -d "$OUTPUT_DIR" ]]; then
  echo "Output directory '$OUTPUT_DIR' does not exist. Creating it..."
  mkdir -p "$OUTPUT_DIR"
fi

# Process each markdown file in the input directory
for filepath in "$INPUT_DIR"/*.md; do
  if [[ -f "$filepath" ]]; then
    # Extract the base filename without the directory and extension
    filename=$(basename "$filepath" .md)
    # Construct the document's name
    document_name="$filename"
    # Construct the output .docx file path
    output_docx="$OUTPUT_DIR/$filename.docx"

    # Create a temporary file to add the YAML front matter and \newpage
    temp_file=$(mktemp)
    cat <<EOF > "$temp_file.md"
---
title: "document_name"
subtitle: "IT-05 Rating Assessment"
date: "$(date +%Y-%m-%d)"
version: "v0.0.1"
---
\newpage
EOF
    # Append the contents of the original Markdown file
    cat "$filepath" >> "$temp_file.md"

    # Run the convert-to-word.sh script with the variablized filenames
    ./convert-to-word.sh "$document_name" "$temp_file.md" "$output_docx"
  fi
done

echo "All files have been processed."
