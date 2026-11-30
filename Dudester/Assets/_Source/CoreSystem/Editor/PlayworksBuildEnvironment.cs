using System;
using System.IO;
using UnityEditor;
using UnityEngine;

namespace CoreSystem
{
    // Playworks 7.2 targets .NET Framework 4.7. Use the official reference-only
    // package locally when the machine has no 4.7 targeting pack (no admin needed).
    [InitializeOnLoad]
    internal static class PlayworksBuildEnvironment
    {
        static PlayworksBuildEnvironment()
        {
            string systemPack = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86),
                "Reference Assemblies/Microsoft/Framework/.NETFramework/v4.7/RedistList/FrameworkList.xml");
            string localRoot = Path.GetFullPath(Path.Combine(Application.dataPath,
                "../Tools/ReferenceAssemblies/net47/1.0.3/build"));
            if (File.Exists(systemPack) || !File.Exists(Path.Combine(localRoot, ".NETFramework/v4.7/RedistList/FrameworkList.xml")))
                return;

            // Process scope only: inherited by Playworks' compiler, never changes
            // Windows environment variables or Unity's runtime/API compatibility.
            if (string.IsNullOrEmpty(Environment.GetEnvironmentVariable("TargetFrameworkRootPath")))
                Environment.SetEnvironmentVariable("TargetFrameworkRootPath", localRoot);
        }
    }
}
