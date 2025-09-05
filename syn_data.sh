#!/bin/bash

infra_path=/home/yuchen/ai_infra/infra_dl_training_sdk
library_path=${infra_path}/libs
data_gen_path=${infra_path}/data/data_gen_tts
syn_data_path=${data_gen_path}/syn_outputs
kw_list_path=${data_gen_path}/kw_lists/Zbit_Lock8_add.txt

mkdir -p ${syn_data_path}
mkdir -p ${data_gen_path}/kw_lists

output_name=Zbit_Lock8_Index_CHNref
num_speaker=5
num_samples=1

CUDA_device=4 #start index for GPU
num_processes=4 #will use start till start - 1 GPU

# ref_manifest='/local8TB/data/audio/TTS_audios/TTS_ref_ENG/ENG_train_spkrs_2_3k_filt.json'
# ref_manifest='/nfs/ssd18_RO/projects/boltzmann/TTS_ref_CHN/spkr_dict_Firered_pred.json'
ref_manifest='/nfs/ssd18_RO/data/manifests/Emilia_CHN_merged_5_7k_spkr_dict.json'
# ref_manifest='/nfs/ssd18_RO/data/manifests/Emilia_ENG_merged_5_8k_spkr_dict.json'
# ref_manifest='/local8TB/data/audio/TTS_audios/TTS_ref_JAP/jsut_10refs.json'
# ref_manifest='/local8TB/data/audio/TTS_audios/TTS_ref_KR/KR_train_spkrs_2k_5aud_textlbl.json'
resample_script_path=${library_path}/Aizip-Audiotest/scripts/resample.py
trim_script_path=${library_path}/Aizip-Audiotest/scripts/trim_silence.py

# CUDA_VISIBLE_DEVICES=$CUDA_device python synthesize_multi.py --num_speakers $num_speaker --num_samples $num_samples --ref_manifest $ref_manifest --kw_list $kw_list_path --output_dir $output_path --seed 44

#multiprocess synthesis
for (( i=CUDA_device; i<$((CUDA_device + num_processes)); i++ ))
do
  echo "Lauched for device $i"
  # Place your desired command here
  output_path=${syn_data_path}/${output_name}_${i}
  mkdir $output_path
  CUDA_VISIBLE_DEVICES=$i python indextts/infer_multi.py --num_speakers $num_speaker --num_samples $num_samples --ref_manifest $ref_manifest --kw_list $kw_list_path --output_dir $output_path --seed $i &
done
wait #wait for all parallel commands to finish

output_path_aggre=${syn_data_path}/${output_name}
mkdir $output_path_aggre
for (( i=CUDA_device; i<$((CUDA_device + num_processes)); i++ ))
do
  echo "Copying ${i}"
  output_path=${syn_data_path}/${output_name}_${i}
  cp -r ${output_path}/* $output_path_aggre
  rm -r ${output_path}
done

#resample
echo "Resample Starts"
res_output_path=${output_path_aggre}_16k
mkdir $res_output_path
python $resample_script_path --input_path $output_path_aggre --output_path $res_output_path --rec_depth 2 --target_sr 16000 --output_extension .flac
rm -r $output_path_aggre

# #trim
echo "Trim Starts"
trim_output_path=${output_path_aggre}_16k_trim
mkdir $trim_output_path
python $trim_script_path --input_path $res_output_path --output_path $trim_output_path --rec_depth 2 --top_dB 25 --output_extension .flac
rm -r $res_output_path

#rename and make tar file
mv $trim_output_path $output_path_aggre
cd ${syn_data_path}
tar -cf ${output_name}.tar $output_name
rm -r $output_name