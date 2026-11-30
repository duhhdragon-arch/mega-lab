# O plugin do ML Kit referencia os leitores de chinês, devanágari, japonês e
# coreano, mas o app só usa o latino (comprovantes em português). Sem estas
# linhas o R8 recusa o build de release por "classes faltando".
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
